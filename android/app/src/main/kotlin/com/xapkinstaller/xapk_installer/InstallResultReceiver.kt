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
 * 导致确认页根本不出现，会话随后被系统以 STATUS_FAILURE_ABORTED 结束。
 * 这里既把 Intent 存下来等应用回到前台重拉，也记录「确认页到底有没有成功拉起」，
 * 好在失败时区分「用户点了取消」和「系统把弹窗拦了」。
 */
object PendingInstall {
    @Volatile
    private var confirm: Intent? = null
    private var activityRef = WeakReference<Activity>(null)

    /** 本次会话是否成功拉起过系统确认页。 */
    @Volatile
    var confirmShown: Boolean = false
        private set

    /** 拉起时抛出的异常原文，ROM 拦截时它比状态码有用。 */
    @Volatile
    var lastError: String? = null
        private set

    /** 是否已经提交安装、正等用户确认。 */
    @Volatile
    private var awaitingConfirm: Boolean = false

    /** 提交后应用是否切到过后台/失焦——确认页真的出现才会这样。 */
    @Volatile
    var sawPause: Boolean = false
        private set

    var blocked: Boolean = false
        private set

    fun attach(activity: Activity) {
        activityRef = WeakReference(activity)
    }

    fun markAwaitingConfirm() {
        awaitingConfirm = true
        sawPause = false
    }

    /** 应用失焦/退到后台：说明有别的界面（通常就是系统确认页）盖了上来。 */
    fun onActivityPaused() {
        if (awaitingConfirm) sawPause = true
    }

    /** 广播里拿到用户的确认 Intent。返回 true 表示已成功拉起。 */
    fun deliver(context: Context, intent: Intent): Boolean {
        val ok = start(intent)
        confirm = if (ok) null else intent
        if (ok) confirmShown = true
        blocked = !ok
        return ok
    }

    private fun start(intent: Intent): Boolean {
        val ctx = activityRef.get() ?: Bridge.appContext
        if (ctx == null) {
            lastError = "没有可用的 Context"
            return false
        }
        return runCatching {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            ctx.startActivity(intent)
            true
        }.onFailure {
            lastError = "${it.javaClass.simpleName}: ${it.message}"
            android.util.Log.w("XapkInstaller", "start confirm page failed: $lastError")
        }.getOrDefault(false)
    }

    /** 回到前台/重试时再拉一次；失败时保留 Intent，下一次还能再试。 */
    fun retryFromForeground(): Boolean {
        val i = confirm ?: return false
        val ok = start(i)
        if (ok) {
            confirm = null
            confirmShown = true
            blocked = false
        }
        return ok
    }

    fun reset() {
        confirm = null
        blocked = false
        confirmShown = false
        lastError = null
        awaitingConfirm = false
        sawPause = false
    }
}

/** 接收 PackageInstaller 的最终结果（用户确认后由系统回调）。 */
class InstallResultReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_RESULT = "com.xapkinstaller.xapk_installer.INSTALL_RESULT"

        /**
         * 给用户看的失败原因，保留系统原始码，便于排查。
         *
         * [confirmShown] 说明系统确认页有没有真的出现——同样是 ABORTED，
         * 「弹窗被系统吞了」和「用户在弹窗里点了取消」是两种完全不同的处理办法。
         */
        fun explain(status: Int, rawMsg: String?, confirmShown: Boolean = true): String {
            val base = when (status) {
                PackageInstaller.STATUS_FAILURE_ABORTED ->
                    if (confirmShown) "安装被取消（ABORTED 3）"
                    else "安装确认弹窗没有弹出（ABORTED 3）"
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
        val sessionId = intent.getIntExtra("session_id", -1)
        android.util.Log.d(
            "XapkInstaller",
            "receiver status=$status session=$sessionId msg=$rawMsg " +
                "confirmShown=${PendingInstall.confirmShown} sawPause=${PendingInstall.sawPause} " +
                "lastError=${PendingInstall.lastError}"
        )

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

        // 我们自己 abandonSession 时系统同样会回一条 ABORTED；真实原因早就报过了，别覆盖它。
        // 上一次尝试迟到的 ABORTED 也按同样方式处理。
        if (status == PackageInstaller.STATUS_FAILURE_ABORTED &&
            (InstallAttempt.abandonedByUs ||
                InstallAttempt.failReason != null ||
                (sessionId >= 0 && InstallAttempt.sessionId >= 0 && sessionId != InstallAttempt.sessionId))
        ) {
            android.util.Log.d("XapkInstaller", "ignore stale/self-inflicted ABORTED, session=$sessionId")
            PendingInstall.reset()
            return
        }

        val confirmShown = PendingInstall.confirmShown
        val sawPause = PendingInstall.sawPause
        val confirmError = PendingInstall.lastError
        PendingInstall.reset()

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
            // Flutter 还连着就由它的顶部 toast 呈现；只有界面已不在时才用系统
            // Toast 兜底，避免同一个结果弹两次。
            if (Bridge.sink == null) {
                runCatching { Toast.makeText(context, "安装成功", Toast.LENGTH_SHORT).show() }
            }
        } else {
            // 确认页出现过、应用也确实失焦过，才算用户真的看到了那个弹窗。
            val dialogSeen = confirmShown && sawPause
            val message = explain(
                status,
                rawMsg,
                confirmShown = if (status == PackageInstaller.STATUS_FAILURE_ABORTED) dialogSeen else true,
            )
            val hint = when (status) {
                PackageInstaller.STATUS_FAILURE_ABORTED ->
                    if (dialogSeen) {
                        "用户在系统弹窗里取消了安装；如果不是本人操作，检查是否误触了返回键。"
                    } else {
                        "系统确认弹窗没有弹出：ROM 拦截了后台拉起界面。" +
                            (confirmError?.let { "（拉起失败：$it）" } ?: "") +
                            "请在系统设置里给本应用开启「后台弹出界面」/「悬浮窗」，" +
                            "小米系机型还要在开发者选项里打开「USB 安装」。"
                    }
                PackageInstaller.STATUS_FAILURE_BLOCKED ->
                    "系统/Play 保护拦截了安装，请在系统设置里允许本应用安装未知应用，" +
                        "并关闭厂商的纯净模式/应用净化。"
                else -> null
            }
            Prefs.saveResult(context, "failure", message, pkg)
            Bridge.result("failure", message, pkg)
            hint?.let { Bridge.log("session", it) }
            if (Bridge.sink == null) {
                runCatching { Toast.makeText(context, message, Toast.LENGTH_LONG).show() }
            }
        }
    }
}
