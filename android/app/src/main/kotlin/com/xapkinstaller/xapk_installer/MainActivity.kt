package com.xapkinstaller.xapk_installer

import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "xapk/control"
        const val EVENTS = "xapk/events"
        const val REQ_PICK = 4242
    }

    private val main = Handler(Looper.getMainLooper())
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Bridge.appContext = applicationContext
        PendingInstall.attach(this)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, EVENTS).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                Bridge.sink = events
            }

            override fun onCancel(arguments: Any?) {
                Bridge.sink = null
            }
        })

        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            android.util.Log.d("XapkInstaller", "channel call: ${call.method} args=${call.arguments}")
            when (call.method) {
                "deviceInfo" -> result.success(
                    mapOf(
                        "sdk" to Build.VERSION.SDK_INT,
                        "release" to Build.VERSION.RELEASE,
                        "brand" to Build.BRAND,
                        "model" to Build.MODEL,
                    )
                )

                "permissions" -> result.success(permissionsMap())

                "openInstallSettings" -> {
                    Installer(this).openInstallSettings(); result.success(true)
                }

                "openStorageSettings" -> {
                    Installer(this).openStorageSettings(); result.success(true)
                }

                "pick" -> pickXapk(result)

                "inboxName" -> result.success(Prefs.inboxDisplayName(this))

                "clearInbox" -> {
                    Prefs.clearInbox(this); result.success(true)
                }

                "inspect" -> inspect(result)

                "install" -> {
                    val withObbs = call.argument<Boolean>("obbs") ?: false
                    val file = Prefs.inbox(this)
                    android.util.Log.d("XapkInstaller", "install: obbs=$withObbs file=$file exists=${file?.exists()}")
                    if (file == null) { result.error("no_file", "还没有选择 XAPK", null); return@setMethodCallHandler }
                    Thread {
                        runCatching { inspectAny(file) }.onSuccess { info ->
                            android.util.Log.d("XapkInstaller", "install: re-inspected ${info.packageName} splits=${info.splits.size}")
                            main.post {
                                result.success(true)
                                Installer(this).install(file, info, withObbs)
                            }
                        }.onFailure {
                            android.util.Log.e("XapkInstaller", "install: inspect failed", it)
                            main.post { result.error("inspect_failed", it.message, null) }
                        }
                    }.start()
                    return@setMethodCallHandler
                }

                "writeObbs" -> {
                    val file = Prefs.inbox(this)
                    if (file == null) { result.error("no_file", "还没有选择 XAPK", null); return@setMethodCallHandler }
                    Thread {
                        val r = runCatching {
                            val info = inspectAny(file)
                            Installer(this).writeObbs(file, info)
                        }
                        main.post { result.success(r.getOrElse { mapOf("ok" to false, "reason" to it.message) }) }
                    }
                    return@setMethodCallHandler
                }

                "installedInfo" -> {
                    val pkg = call.argument<String>("package")
                    result.success(Installer(this).itemInfo(pkg))
                }

                "launch" -> {
                    val pkg = call.argument<String>("package") ?: ""
                    result.success(Installer(this).launch(pkg))
                }

                "lastResult" -> result.success(Prefs.lastResult(this))

                "retryConfirm" -> {
                    val ok = PendingInstall.retryFromForeground()
                    if (ok) Bridge.log("session", "已重新弹出系统安装确认")
                    result.success(ok)
                }

                "pendingConfirm" -> result.success(PendingInstall.blocked)

                "keepScreen" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    runOnUiThread {
                        if (on) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    /** 选中的是单包 .apk 就直接当安装包，否则按 XAPK/APKS 压缩容器解析。 */
    private fun inspectAny(file: File): XapkInfo =
        if (file.name.endsWith(".apk", ignoreCase = true)) XapkReader.inspectApk(file)
        else XapkReader.inspect(file)

    private fun permissionsMap(): Map<String, Any?> {
        val inst = Installer(this)
        return mapOf(
            "installAllowed" to inst.canInstall(),
            "storageAllowed" to inst.canWriteObbs(),
            "sdk" to Build.VERSION.SDK_INT,
        )
    }

    private fun pickXapk(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "正在选择文件", null)
            return
        }
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    "application/zip",
                    "application/octet-stream",
                    "application/vnd.android.package-archive",
                    "application/x-zip-compressed",
                    "*/*",
                )
            )
        }
        runCatching { startActivityForResult(intent, REQ_PICK) }
            .onFailure {
                pendingPick = null
                result.error("pick_failed", it.message, null)
            }
    }

    override fun onPause() {
        // 提交安装后失去焦点，通常意味着系统安装确认页真的盖了上来；
        // 结果广播靠这一点区分「用户点了取消」和「弹窗根本没出现」。
        PendingInstall.onActivityPaused()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        PendingInstall.attach(this)
        // 后台广播被 ROM 拦截时，回到前台补拉一次系统确认弹窗
        if (PendingInstall.retryFromForeground()) {
            Bridge.log("session", "已重新弹出系统安装确认")
        }
    }

    @Deprecated("FlutterActivity 仍走这个回调")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK) {
            val result = pendingPick
            pendingPick = null
            if (result == null) return
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                result.success(mapOf("cancelled" to true))
                return
            }
            Thread {
                val r = runCatching {
                    // 先清掉上一份导入（否则会删掉即将写入的同名文件）
                    Prefs.clearInbox(this)
                    Bridge.progress("import", 0, 0, "正在读取文件……")
                    val (file, name) = XapkReader.importUri(this, uri) { done, total ->
                        Bridge.progress(
                            "import", done, total,
                            "导入 ${Installer.hSize(done)}${if (total > 0) " / ${Installer.hSize(total)}" else ""}"
                        )
                    }
                    Prefs.setInbox(this, file, name)
                    mapOf("cancelled" to false, "name" to name, "bytes" to file.length(), "path" to file.absolutePath)
                }
                main.post { result.success(r.getOrElse { mapOf("cancelled" to true, "error" to it.message) }) }
            }.start()
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun inspect(result: MethodChannel.Result) {
        val file = Prefs.inbox(this)
        if (file == null) {
            result.success(mapOf("ok" to false, "reason" to "no_file"))
            return
        }
        val display = Prefs.inboxDisplayName(this) ?: file.name
        Thread {
            val r = runCatching {
                val info = inspectAny(file)
                val installed = Installer(this).itemInfo(info.packageName)
                val iconBytes = XapkReader.readIconEntry(file, info.iconEntry)
                mapOf<String, Any?>(
                    "ok" to true,
                    "displayName" to info.displayName.ifBlank { display },
                    "packageName" to info.packageName,
                    "versionName" to info.versionName,
                    "versionCode" to info.versionCode,
                    "minSdk" to info.minSdk,
                    "icon" to iconBytes,
                    "splits" to info.splits.map {
                        mapOf(
                            "file" to it.file,
                            "bytes" to it.bytes,
                            "type" to it.type,
                            "label" to it.label,
                        )
                    },
                    "obbs" to info.obbs.map { mapOf("file" to it.file, "bytes" to it.bytes) },
                    "installed" to (installed["installed"] == true),
                    "installedVersionName" to installed["versionName"],
                    "installedVersionCode" to installed["versionCode"],
                )
            }
            main.post {
                result.success(r.getOrElse { mapOf("ok" to false, "reason" to (it.message ?: "解析失败")) })
            }
        }.start()
    }
}
