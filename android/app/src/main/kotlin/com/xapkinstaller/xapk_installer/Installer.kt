package com.xapkinstaller.xapk_installer

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.io.FileOutputStream
import java.util.zip.ZipFile

/** Flutter <-> 原生 的事件出口。 */
object Bridge {
    var sink: EventChannel.EventSink? = null

    /** 应用级 Context，供广播接收器/后台线程拉起系统弹窗时使用。 */
    @Volatile
    var appContext: Context? = null

    private val main = Handler(Looper.getMainLooper())

    fun emit(map: Map<String, Any?>) {
        android.util.Log.d("XapkInstaller", "emit -> ${map["type"]}/${map["phase"]} ${map["message"] ?: ""} sink=${sink != null}")
        main.post { runCatching { sink?.success(map) } }
    }

    fun progress(phase: String, done: Long, total: Long, message: String) {
        emit(
            mapOf(
                "type" to "progress",
                "phase" to phase,
                "done" to done,
                "total" to total,
                "percent" to if (total > 0) (done * 100.0 / total) else 0.0,
                "message" to message,
            )
        )
    }

    fun log(phase: String, message: String) {
        emit(mapOf("type" to "log", "phase" to phase, "message" to message))
    }

    fun result(status: String, message: String, packageName: String? = null) {
        emit(mapOf("type" to "result", "status" to status, "message" to message, "package" to packageName))
    }
}

object Prefs {
    private fun sp(ctx: Context) = ctx.getSharedPreferences("xapk_installer", Context.MODE_PRIVATE)

    fun inbox(ctx: Context): File? = sp(ctx).getString("inbox", null)?.let { File(it) }?.takeIf { it.isFile }

    fun inboxDisplayName(ctx: Context): String? = sp(ctx).getString("inbox_name", null)

    fun setInbox(ctx: Context, file: File, displayName: String) {
        sp(ctx).edit().putString("inbox", file.absolutePath).putString("inbox_name", displayName).apply()
    }

    fun clearInbox(ctx: Context) {
        inbox(ctx)?.delete()
        sp(ctx).edit().remove("inbox").remove("inbox_name").apply()
    }

    fun saveResult(ctx: Context, status: String, message: String, packageName: String?) {
        sp(ctx).edit()
            .putString("last_status", status)
            .putString("last_message", message)
            .putString("last_package", packageName)
            .apply()
    }

    fun lastResult(ctx: Context): Map<String, Any?>? {
        val s = sp(ctx).getString("last_status", null) ?: return null
        val r = mapOf<String, Any?>(
            "type" to "result",
            "status" to s,
            "message" to sp(ctx).getString("last_message", ""),
            "package" to sp(ctx).getString("last_package", null),
        )
        sp(ctx).edit().remove("last_status").remove("last_message").remove("last_package").apply()
        return r
    }
}

class Installer(private val ctx: Context) {

    private val pm: PackageManager get() = ctx.packageManager

    fun itemInfo(pkg: String?): Map<String, Any?> {
        if (pkg.isNullOrBlank()) return mapOf("installed" to false)
        return runCatching {
            @Suppress("DEPRECATION")
            val info = if (Build.VERSION.SDK_INT >= 33)
                pm.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0))
            else pm.getPackageInfo(pkg, 0)
            val vc = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
            mapOf(
                "installed" to true,
                "versionCode" to vc,
                "versionName" to info.versionName,
                "label" to (info.applicationInfo?.let { pm.getApplicationLabel(it).toString() } ?: ""),
            )
        }.getOrElse { mapOf("installed" to false) }
    }

    fun launch(pkg: String): Boolean = runCatching {
        val intent = pm.getLaunchIntentForPackage(pkg) ?: return false
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(intent)
        true
    }.getOrDefault(false)

    fun canInstall(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            pm.canRequestPackageInstalls()
        else true

    fun canWriteObbs(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) Environment.isExternalStorageManager() else true

    fun openInstallSettings() {
        val i = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${ctx.packageName}"))
        } else {
            Intent(Settings.ACTION_SECURITY_SETTINGS)
        }
        startSafely(i)
    }

    fun openStorageSettings() {
        val i = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R)
            Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:${ctx.packageName}"))
        else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}"))
        startSafely(i)
    }

    private fun startSafely(i: Intent) {
        runCatching { i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); ctx.startActivity(i) }
    }

    /** 只写 OBB，不动 APK。 */
    fun writeObbs(xapk: File, info: XapkInfo): Map<String, Any?> {
        if (info.obbs.isEmpty()) return mapOf("ok" to true, "written" to 0, "skipped" to true)
        if (!canWriteObbs()) return mapOf("ok" to false, "reason" to "no_storage_permission")
        var written = 0
        val root = Environment.getExternalStorageDirectory()
        ZipFile(xapk).use { zip ->
            for ((idx, obb) in info.obbs.withIndex()) {
                val e = zip.getEntry(obb.file) ?: continue
                val dest = obbDestination(root, info, obb.file, idx)
                dest.parentFile?.mkdirs()
                zip.getInputStream(e).use { ins ->
                    FileOutputStream(dest).use { out ->
                        val buf = ByteArray(512 * 1024)
                        var done = 0L
                        var last = 0L
                        while (true) {
                            val n = ins.read(buf)
                            if (n <= 0) break
                            out.write(buf, 0, n)
                            done += n
                            if (done - last > 8L * 1024 * 1024) {
                                last = done
                                Bridge.progress("obbs", written * 1000L + done, info.obbs.sumOf { it.bytes } * 1000L, "写入 OBB ${dest.name}")
                            }
                        }
                    }
                }
                written++
                Bridge.log("obbs", "已写入 ${dest.absolutePath}")
            }
        }
        return mapOf("ok" to true, "written" to written)
    }

    private fun obbDestination(root: File, info: XapkInfo, entry: String, index: Int): File {
        val norm = entry.replace('\\', '/')
        if (norm.startsWith("Android/obb/", true)) return File(root, norm)
        val pkg = info.packageName ?: "unknown.package"
        val dir = File(root, "Android/obb/$pkg")
        val base = norm.substringAfterLast('/')
        val looksLikeObb = Regex("^(main|patch)\\.\\d+\\..*\\.obb$", RegexOption.IGNORE_CASE).matches(base)
        val name = if (looksLikeObb) base
        else {
            val kind = if (index == 0) "main" else "patch"
            "$kind.${info.versionCode}.$pkg.obb"
        }
        return File(dir, name)
    }

    fun install(xapk: File, info: XapkInfo, withObbs: Boolean) {
        Thread {
            var sessionId = -1
            try {
                android.util.Log.d(
                    "XapkInstaller",
                    "install() xapk=$xapk pkg=${info.packageName} splits=${info.splits.size} canInstall=${canInstall()}"
                )
                if (info.splits.isEmpty()) {
                    finish("failure", "XAPK 里没有找到 APK")
                    return@Thread
                }
                if (!canInstall()) {
                    finish("failure", "还没有允许安装未知应用")
                    return@Thread
                }
                Bridge.log("session", "检查安装会话……")
                val totalBytes = info.splits.sumOf { it.bytes }
                val extractDir = File(ctx.cacheDir, "apks").apply { deleteRecursively(); mkdirs() }

                // 1) 解出 split APK（直接选中的单包 apk 不用解）
                val files = ArrayList<File>()
                var done = 0L
                val directApk = xapk.name.endsWith(".apk", ignoreCase = true) && info.splits.size == 1
                if (directApk) {
                    Bridge.log("extract", "单个 APK，跳过解包")
                    files.add(xapk)
                } else {
                    Bridge.log("extract", "从 XAPK 解出 ${info.splits.size} 个 APK……")
                    val wanted = info.splits.associateBy { it.file }
                    ZipFile(xapk).use { zip ->
                        for (e in zip.entries()) {
                            if (e.isDirectory) continue
                            val split = wanted[e.name] ?: continue
                            val dest = File(extractDir, e.name.replace('/', '_'))
                            zip.getInputStream(e).use { ins ->
                                FileOutputStream(dest).use { out ->
                                    val buf = ByteArray(256 * 1024)
                                    while (true) {
                                        val n = ins.read(buf)
                                        if (n <= 0) break
                                        out.write(buf, 0, n)
                                        done += n
                                        if (done % (8L * 1024 * 1024) < 256 * 1024) {
                                            Bridge.progress("extract", done, totalBytes, "解包 ${e.name}")
                                        }
                                    }
                                }
                            }
                            files.add(dest)
                        }
                    }
                }
                Bridge.progress("extract", totalBytes, totalBytes, "解包完成，共 ${files.size} 个 APK")

                // 2) 提交安装会话
                val installer = pm.packageInstaller
                val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
                info.packageName?.let { params.setAppPackageName(it) }
                val sessionId2 = installer.createSession(params)
                sessionId = sessionId2
                android.util.Log.d("XapkInstaller", "session created id=$sessionId2")
                installer.openSession(sessionId2).use { session ->
                    var wrote = 0L
                    for (f in files) {
                        Bridge.log("session", "写入 ${f.name} (${hSize(f.length())})")
                        session.openWrite(f.name, 0, f.length()).use { out ->
                            f.inputStream().use { ins ->
                                val buf = ByteArray(512 * 1024)
                                while (true) {
                                    val n = ins.read(buf)
                                    if (n <= 0) break
                                    out.write(buf, 0, n)
                                    wrote += n
                                    if (wrote % (16L * 1024 * 1024) < 512 * 1024) {
                                        Bridge.progress("session", wrote, totalBytes, "写入安装会话")
                                    }
                                }
                            }
                            session.fsync(out)
                        }
                    }
                    Bridge.progress("session", totalBytes, totalBytes, "会话写入完成，等待系统确认")
                    val cb = Intent(ctx, InstallResultReceiver::class.java)
                        .setAction(InstallResultReceiver.ACTION_RESULT)
                        .putExtra("with_obbs", withObbs)
                        .putExtra("xapk_path", xapk.absolutePath)
                    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
                    val pi = PendingIntent.getBroadcast(ctx, sessionId2, cb, flags)
                    session.commit(pi.intentSender)
                    android.util.Log.d("XapkInstaller", "commit sent for session $sessionId2")
                    Bridge.log("session", "已提交，系统安装确认弹窗马上出现")
                }
                extractDir.deleteRecursively()
            } catch (t: Throwable) {
                android.util.Log.e("XapkInstaller", "install failed: ${t.message}", t)
                runCatching { if (sessionId >= 0) pm.packageInstaller.abandonSession(sessionId) }
                finish("failure", t.message ?: t.toString())
            }
        }.start()
    }

    private fun finish(status: String, message: String, pkg: String? = null) {
        Prefs.saveResult(ctx, status, message, pkg)
        Bridge.result(status, message, pkg)
    }

    companion object {
        fun hSize(b: Long): String = when {
            b >= 1L shl 30 -> String.format("%.1f GB", b / 1073741824.0)
            b >= 1L shl 20 -> String.format("%.1f MB", b / 1048576.0)
            b >= 1L shl 10 -> String.format("%.0f KB", b / 1024.0)
            else -> "$b B"
        }
    }
}
