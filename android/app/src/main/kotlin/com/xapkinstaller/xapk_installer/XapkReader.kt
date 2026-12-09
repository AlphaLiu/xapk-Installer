package com.xapkinstaller.xapk_installer

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.zip.ZipFile

/** XAPK 里的一个 split APK。 */
data class SplitApk(val file: String, val bytes: Long, val type: String, val label: String)

/** XAPK 里的一份 OBB。 */
data class ObbEntry(val file: String, val bytes: Long)

data class XapkInfo(
    val displayName: String,
    val packageName: String?,
    val versionName: String?,
    val versionCode: Long,
    val minSdk: Int,
    val iconEntry: String?,
    val splits: List<SplitApk>,
    val obbs: List<ObbEntry>,
) {
    val baseApk: SplitApk? get() = splits.firstOrNull { it.type == "base" }
}

object XapkReader {

    private val ABI_RE = Regex("(arm64[-_]v8a|armeabi[-_]v7a|armeabi|x86_64|x86|mips|riscv64)", RegexOption.IGNORE_CASE)
    private val DENSITY_RE = Regex("(ldpi|mdpi|hdpi|xhdpi|xxhdpi|xxxhdpi|nodpi|anydpi|tvdpi)", RegexOption.IGNORE_CASE)
    private val LOCALE_RE = Regex("^[a-z]{2}([-_][A-Za-z]{2,4})?$")

    /**
     * 直接选中的单包 APK：文件本身就是安装包，不再去 zip 里找 *.apk。
     * 复用 [inspect] 的清单解析能力，只把 splits 换成「这一个文件」。
     */
    fun inspectApk(file: File): XapkInfo {
        val axml = runCatching {
            file.inputStream().use { ins -> Axml.readManifestFromZip(ins)?.let { Axml.parse(it) } }
        }.getOrNull()
        val fallbackName = file.name.removeSuffix(".apk").ifBlank { file.name }
        return XapkInfo(
            displayName = axml?.label?.takeIf { it.isNotBlank() } ?: fallbackName,
            packageName = axml?.packageName,
            versionName = axml?.versionName,
            versionCode = axml?.versionCode ?: 0L,
            minSdk = axml?.minSdk ?: 0,
            iconEntry = launcherIconEntry(file),
            splits = listOf(SplitApk(file.name, file.length(), "base", "基础包")),
            obbs = emptyList(),
        )
    }

    /** 从 APK 的 res/ 里挑一张最像启动图标的高密度 png。 */
    private fun launcherIconEntry(file: File): String? = runCatching {
        ZipFile(file).use { zip ->
            zip.entries().asSequence()
                .filter { !it.isDirectory && it.name.startsWith("res/") && it.name.endsWith(".png", true) }
                .filter { n ->
                    val lower = n.name.lowercase(Locale.ROOT)
                    lower.contains("ic_launcher") || lower.contains("app_icon") || lower.contains("ic_app")
                }
                .maxByOrNull { densityScore(it.name) }
                ?.name
        }
    }.getOrNull()

    private fun densityScore(entryName: String): Int {
        val lower = entryName.lowercase(Locale.ROOT)
        return when {
            lower.contains("xxxhdpi") -> 640
            lower.contains("xxhdpi") -> 480
            lower.contains("xhdpi") -> 320
            lower.contains("hdpi") -> 240
            lower.contains("mdpi") -> 160
            lower.contains("ldpi") -> 120
            else -> 0
        }
    }

    fun inspect(file: File): XapkInfo {
        val splits = ArrayList<SplitApk>()
        val obbs = ArrayList<ObbEntry>()
        var jsonName: String? = null
        var jsonPkg: String? = null
        var jsonVer: String? = null
        var jsonCode = 0L
        var jsonIcon: String? = null
        var jsonSplits = HashMap<String, String>() // file -> 逻辑 id

        ZipFile(file).use { zip ->
            for (e in zip.entries()) {
                if (e.isDirectory) continue
                val n = e.name
                when {
                    n.endsWith(".apk", true) -> splits += SplitApk(n, e.size, classify(n, splits.size), labelFor(n))
                    n.endsWith(".obb", true) ||
                            n.startsWith("Android/obb/", true) ||
                            n.contains("/Android/obb/", true) -> obbs += ObbEntry(n, e.size)
                }
                if (n.equals("manifest.json", true) || n.equals("xapk_manifest.json", true)) {
                    val text = zip.getInputStream(e).bufferedReader().use { it.readText() }
                    val j = runCatching { org.json.JSONObject(text) }.getOrNull()
                    if (j != null) {
                        jsonName = j.optString("name").ifBlank { null }
                        jsonPkg = j.optString("package_name").ifBlank { null } ?: j.optString("package").ifBlank { null }
                        jsonVer = j.optString("version_name").ifBlank { null }
                        jsonCode = j.optLong("version_code", 0L)
                        jsonIcon = j.optString("icon").ifBlank { null }
                        val arr = j.optJSONArray("split_apks")
                        if (arr != null) {
                            for (i in 0 until arr.length()) {
                                val o = arr.optJSONObject(i) ?: continue
                                val f = normalize(o.optString("file"))
                                if (f.isNotBlank()) jsonSplits[f] = o.optString("id")
                            }
                        }
                    }
                }
            }

            // 用 base APK 里的 AndroidManifest 补齐 package / version（JSON 可能缺）
            val baseEntry = splits.firstOrNull { it.type == "base" } ?: splits.minByOrNull { it.bytes }
            var axml: Axml.Info? = null
            if (baseEntry != null) {
                val ze = zip.getEntry(baseEntry.file)
                if (ze != null) {
                    axml = runCatching {
                        zip.getInputStream(ze).use { ins ->
                            Axml.readManifestFromZip(ins)?.let { Axml.parse(it) }
                        }
                    }.getOrNull()
                }
            }

            val ordered = splits.sortedWith(compareBy({ if (it.type == "base") 0 else 1 }, { it.file })).map { s ->
                val logical = jsonSplits[normalize(s.file)] ?: s.file
                s.copy(label = splitLabel(s.file, logical, s.type))
            }

            return XapkInfo(
                displayName = jsonName ?: axml?.label ?: file.nameWithoutExtension,
                packageName = jsonPkg ?: axml?.packageName,
                versionName = jsonVer ?: axml?.versionName,
                versionCode = if (jsonCode > 0) jsonCode else (axml?.versionCode ?: 0L),
                minSdk = axml?.minSdk ?: 0,
                iconEntry = jsonIcon ?: "icon.png",
                splits = ordered,
                obbs = obbs,
            )
        }
    }

    fun readIconEntry(file: File, entryName: String?): ByteArray? {
        if (entryName.isNullOrBlank()) return null
        return runCatching {
            ZipFile(file).use { zip ->
                val e = zip.getEntry(entryName) ?: zip.entries().asSequence()
                    .firstOrNull { it.name.endsWith("/$entryName") || it.name.equals(entryName, true) }
                if (e == null || e.size > 6L * 1024 * 1024) null
                else zip.getInputStream(e).readBytes()
            }
        }.getOrNull()
    }

    /** 把 SAF Uri 复制进应用缓存，返回本地文件。 */
    fun importUri(ctx: Context, uri: Uri, onProgress: (Long, Long) -> Unit): Pair<File, String> {
        val resolver = ctx.contentResolver
        val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
        } ?: "imported.xapk"
        val total = resolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getLong(0) else 0L
        } ?: 0L

        val dir = File(ctx.cacheDir, "inbox").apply { mkdirs() }
        val target = File(dir, name.replace(Regex("[^A-Za-z0-9._-]"), "_"))
        resolver.openInputStream(uri)?.use { ins ->
            FileOutputStream(target).use { out ->
                val buf = ByteArray(256 * 1024)
                var done = 0L
                var last = 0L
                while (true) {
                    val n = ins.read(buf)
                    if (n <= 0) break
                    out.write(buf, 0, n)
                    done += n
                    if (done - last > 4L * 1024 * 1024) { last = done; onProgress(done, total) }
                }
                onProgress(done, total)
            }
        } ?: throw IllegalStateException("无法读取所选文件")
        return target to name
    }

    private fun normalize(p: String): String = p.replace('\\', '/')

    private fun labelFor(file: String): String =
        file.substringAfterLast('/').removeSuffix(".apk")

    private fun classify(file: String, index: Int): String {
        val n = file.lowercase(Locale.ROOT)
        val bare = n.substringAfterLast('/')
        return when {
            index == 0 || bare == "base.apk" || bare.startsWith("base") -> "base"
            n.contains("config.arm") || n.contains("config.x86") || n.contains("config.mips") ||
                    ABI_RE.containsMatchIn(bare) -> "abi"
            DENSITY_RE.containsMatchIn(bare) -> "density"
            bare.contains("config.") -> {
                val seg = bare.substringAfter("config.").substringBefore(".apk").replace("_", "-")
                if (LOCALE_RE.matches(seg) || seg.contains("locale")) "locale" else "feature"
            }
            else -> "feature"
        }
    }

    private fun splitLabel(file: String, logicalId: String, type: String): String {
        val bare = file.substringAfterLast('/').removeSuffix(".apk")
        return when (type) {
            "base" -> "base.apk"
            "abi" -> bare.replace("config.", "").replace("_", "-")
            "density" -> bare.replace("config.", "")
            "locale" -> bare.replace("config.", "").replace("_", "-")
            else -> logicalId.ifBlank { bare }
        }
    }
}
