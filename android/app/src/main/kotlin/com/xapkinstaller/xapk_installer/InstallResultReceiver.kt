package com.xapkinstaller.xapk_installer

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.widget.Toast
import java.io.File
import java.lang.ref.WeakReference

/**
 * 系统「确认安装」弹窗的 Intent 暂存。
 *
 * 部分 ROM（MIUI/HyperOS、ColorOS、EMUI 等）会拦截后台广播拉起 Activity，
 * 导致弹窗一闪不出、会话超时后返回 STATUS_FAILURE_ABORTED（用户看到「安装被取消」）。
 * 这里把 Intent 存下来，等应用回到前台时由 Activity 再次拉起。
 */
object PendingInstall {
    @Volatile
    private var confirm: Intent? = null
    private var activityRef = WeakReference<Activity>(null)
    var blocked: Boolean = false
        private set

    fun attach(activity: Activity) {
        activityRef = WeakReference(activity)
    }

    /** 广播里拿到用户的确认 Intent。返回 true 表示已成功拉起。 */
    fun deliver(context: Context, intent: Intent): Boolean {
        val ok = start(intent)
        confirm = if (ok) null else intent
        blocked = !ok
        return ok
    }

    private fun start(intent: Intent): Boolean = runCatching {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val ctx = activityRef.get() ?: (Bridge.appContext ?: return false)
        ctx.startActivity(intent)
        true
    }.getOrDefault(false)

    /** 回到前台时补一次拉起，避免被后台限制吞掉。 */
    fun retryFromForeground(): Boolean {
        val i = confirm ?: return false
        confirm = null
        val ok = start(i)
        if (ok) blocked = false
        return ok
    }

    fun clear() {
        confirm = null
        blocked = false
    }
}

/** 接收 PackageInstaller 的最终结果（用户确认后由系统回调）。 */
class InstallResultReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_RESULT = "com.xapkinstaller.xapk_installer.INSTALL_RESULT"

        /** 给用户看的失败原因，保留系统原始码，便于排查。 */
        fun explain(status: Int, rawMsg: String?): String {
            val base = when (status) {
                PackageInstaller.STATUS_FAILURE_ABORTED -> "安装被取消（ABORTED 3）"
                PackageInstaller.STATUS_FAILURE_BLOCKED -> "被系统阻止（BLOCKED 4）"
                PackageInstaller.STATUS_FAILURE_CONFLICT -> "与已安装版本冲突（CONFLICT 5，通常是签名不一致）"
                PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> "与当前设备不兼容（INCOMPATIBLE 6，ABI/架构不匹配）"
                PackageInstaller.STATUS_FAILURE_INVALID -> "安装包无效或已损坏（INVALID 7）"
                PackageInstaller.STATUS_FAILURE_STORAGE -> "存储空间不足（STORAGE 8）"
                else -> "安装失败（code=$status）"
            }
            val detail = rawMsg?.takeIf { it.isNotBlank() && it != "null" }
            return if (detail != null) "$base：$detail" else base
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != null && intent.action != ACTION_RESULT) return
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, Int.MIN_VALUE)
        val rawMsg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        android.util.Log.d("XapkInstaller", "receiver status=$status msg=$rawMsg")

        // 有些机型会先投递一次不带 extras 的空广播，直接忽略。
        if (status == Int.MIN_VALUE) return

        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val confirm = if (android.os.Build.VERSION.SDK_INT >= 33)
                intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
            else intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
            if (confirm != null) {
                val ok = PendingInstall.deliver(context, confirm)
                Bridge.log(
                    "session",
                    if (ok) "系统安装确认弹窗已弹出" else "系统拦截了弹窗，回到应用后会再试一次"
                )
                Bridge.emit(mapOf("type" to "confirm", "blocked" to !ok))
            } else {
                Bridge.log("session", "系统确认弹窗参数为空，可能被系统拦截")
                Bridge.emit(mapOf("type" to "confirm", "blocked" to true))
            }
            return
        }

        PendingInstall.clear()
        val pkgs = intent.getStringArrayExtra("android.content.pm.extra.PACKAGE_NAMES")
        val pkg = pkgs?.firstOrNull()

        if (status == PackageInstaller.STATUS_SUCCESS) {
            val withObbs = intent.getBooleanExtra("with_obbs", false)
            val xapkPath = intent.getStringExtra("xapk_path")
            if (withObbs && xapkPath != null) {
                runCatching {
                    val xapk = File(xapkPath)
                    if (xapk.isFile) {
                        val info = XapkReader.inspect(xapk)
                        Bridge.log("obbs", "安装成功，开始写入 ${info.obbs.size} 个 OBB")
                        val r = Installer(context.applicationContext).writeObbs(xapk, info)
                        if (r["ok"] != true) Bridge.log("obbs", "OBB 写入失败：${r["reason"]}")
                    }
                }.onFailure { Bridge.log("obbs", "OBB 写入异常：${it.message}") }
            }
            Prefs.saveResult(context, "success", "安装成功", pkg)
            Bridge.result("success", "安装成功", pkg)
            runCatching { Toast.makeText(context, "安装成功", Toast.LENGTH_SHORT).show() }
        } else {
            val message = explain(status, rawMsg)
            val hint = when (status) {
                PackageInstaller.STATUS_FAILURE_ABORTED ->
                    "没有看到确认弹窗？可能是 ROM 阻止了后台弹窗，或确认时点了取消。可再试一次。"
                PackageInstaller.STATUS_FAILURE_BLOCKED ->
                    "系统/Play 保护拦截了安装，请在系统设置里允许本应用安装未知应用。"
                else -> null
            }
            Prefs.saveResult(context, "failure", message, pkg)
            Bridge.result("failure", message, pkg)
            hint?.let { Bridge.log("session", it) }
            runCatching { Toast.makeText(context, message, Toast.LENGTH_LONG).show() }
        }
    }
}
