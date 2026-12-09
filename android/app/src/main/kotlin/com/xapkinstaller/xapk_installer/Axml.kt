package com.xapkinstaller.xapk_installer

import java.io.ByteArrayOutputStream

/**
 * 极简二进制 AXML（AndroidManifest.xml 编译产物）解析器，只取 XAPK 安装器需要的字段。
 * 不依赖 aapt2，纯字节解析，避免把 200MB+ 的 APK 整包读进内存。
 */
object Axml {

    data class Info(
        val packageName: String? = null,
        val split: String? = null,
        val versionCode: Long = 0,
        val versionName: String? = null,
        val label: String? = null,
        val minSdk: Int = 0,
    )

    private const val TYPE_STRING_POOL = 0x0001
    private const val TYPE_XML = 0x0003
    private const val TYPE_START_TAG = 0x0102
    private const val TYPE_INT_DEC = 0x10
    private const val TYPE_INT_HEX = 0x11
    private const val TYPE_STRING = 0x03
    private const val TYPE_REFERENCE = 0x01

    fun parse(bytes: ByteArray): Info {
        if (bytes.size < 16) return Info()
        val strings = parseStringPool(bytes) ?: return Info()

        var packageName: String? = null
        var split: String? = null
        var versionCode = 0L
        var versionName: String? = null
        var label: String? = null
        var minSdk = 0

        var pos = 8
        val total = bytes.size
        while (pos + 8 <= total) {
            val type = u16(bytes, pos)
            val chunkSize = u32(bytes, pos + 4)
            if (chunkSize < 8) break
            if (type == TYPE_START_TAG) {
                val nameIdx = u32(bytes, pos + 20)
                val attrStart = u16(bytes, pos + 24)
                val attrSize = u16(bytes, pos + 26)
                val attrCount = u16(bytes, pos + 28)
                val tagName = strings.getOrNull(nameIdx) ?: ""
                if (tagName == "manifest" || tagName == "uses-sdk" || tagName == "application") {
                    var a = pos + 16 + attrStart
                    repeat(attrCount) {
                        if (a + 20 > total) return@repeat
                        val attrNameIdx = u32(bytes, a + 4)
                        val rawIdx = u32(bytes, a + 8)
                        val dataType = bytes[a + 15].toInt() and 0xff
                        val data = u32(bytes, a + 16)
                        val attrName = strings.getOrNull(attrNameIdx) ?: ""
                        val value = when (dataType) {
                            TYPE_STRING -> strings.getOrNull(data)
                            TYPE_INT_DEC, TYPE_INT_HEX -> if (tagName == "uses-sdk" && attrName == "minSdkVersion") data.toString() else data.toString()
                            else -> null
                        }
                        when {
                            tagName == "manifest" && attrName == "package" -> packageName = value
                                    ?: strings.getOrNull(rawIdx)
                            tagName == "manifest" && attrName == "split" -> split = value
                                    ?: strings.getOrNull(rawIdx)
                            tagName == "manifest" && attrName == "versionCode" ->
                                versionCode = data.toLong() and 0xffffffffL
                            tagName == "application" && attrName == "versionName" ->
                                versionName = value ?: strings.getOrNull(rawIdx)
                            tagName == "manifest" && attrName == "versionName" ->
                                versionName = versionName ?: value ?: strings.getOrNull(rawIdx)
                            tagName == "application" && attrName == "label" ->
                                if (dataType == TYPE_STRING || rawIdx != 0xffffffff.toInt()) {
                                    label = strings.getOrNull(rawIdx) ?: if (dataType == TYPE_STRING) strings.getOrNull(data) else null
                                }
                            tagName == "uses-sdk" && attrName == "minSdkVersion" ->
                                minSdk = data
                        }
                        if (attrSize > 0) a += attrSize
                    }
                }
            }
            pos += chunkSize
        }
        if (packageName == null) return Info()
        return Info(packageName, split, versionCode, versionName, label, minSdk)
    }

    private fun parseStringPool(bytes: ByteArray): List<String>? {
        val total = bytes.size
        var pos = 8
        while (pos + 8 <= total) {
            val type = u16(bytes, pos)
            val chunkSize = u32(bytes, pos + 4)
            if (chunkSize < 8) return null
            if (type == TYPE_STRING_POOL) {
                val headerSize = u16(bytes, pos + 2)
                val count = u32(bytes, pos + 8)
                val flags = u32(bytes, pos + 16)
                val stringsStart = u32(bytes, pos + 20)
                val dataStart = pos + stringsStart
                val offsetsStart = pos + headerSize
                val utf8 = (flags and 0x100) != 0
                val out = ArrayList<String>(count)
                for (i in 0 until count) {
                    val off = u32(bytes, offsetsStart + i * 4)
                    var p = dataStart + off
                    if (p >= total) { out.add(""); continue }
                    if (utf8) {
                        var len = bytes[p].toInt() and 0xff
                        p += 1
                        if (len and 0x80 != 0) {
                            len = ((len and 0x7f) shl 8) or (bytes[p].toInt() and 0xff)
                            p += 1
                        }
                        var len2 = bytes[p].toInt() and 0xff
                        p += 1
                        if (len2 and 0x80 != 0) {
                            len2 = ((len2 and 0x7f) shl 8) or (bytes[p].toInt() and 0xff)
                            p += 1
                        }
                        val end = minOf(total, p + len2)
                        out.add(String(bytes, p, maxOf(0, end - p), Charsets.UTF_8))
                    } else {
                        var len = u16(bytes, p)
                        p += 2
                        if (len and 0x8000 != 0) {
                            len = ((len and 0x7fff) shl 16) or u16(bytes, p)
                            p += 2
                        }
                        val end = minOf(total, p + len * 2)
                        out.add(String(bytes, p, maxOf(0, end - p), Charsets.UTF_16LE))
                    }
                }
                return out
            }
            if (type == TYPE_XML) { pos += chunkSize; continue }
            if (type == TYPE_START_TAG) return null // 没有字符串池，解析不了
            pos += chunkSize
        }
        return null
    }

    private fun u16(b: ByteArray, o: Int): Int =
        (b[o].toInt() and 0xff) or ((b[o + 1].toInt() and 0xff) shl 8)

    private fun u32(b: ByteArray, o: Int): Int =
        (b[o].toInt() and 0xff) or ((b[o + 1].toInt() and 0xff) shl 8) or
                ((b[o + 2].toInt() and 0xff) shl 16) or ((b[o + 3].toInt() and 0xff) shl 24)

    /** 从一个 APK/ZIP 里只抽 AndroidManifest.xml 的字节（流式，遇到即停，最多 8MB）。 */
    fun readManifestFromZip(input: java.io.InputStream): ByteArray? {
        java.util.zip.ZipInputStream(input).use { zin ->
            var entry = zin.nextEntry
            while (entry != null) {
                if (!entry.isDirectory && entry.name == "AndroidManifest.xml") {
                    val buf = ByteArrayOutputStream()
                    val tmp = ByteArray(64 * 1024)
                    var total = 0
                    while (true) {
                        val n = zin.read(tmp)
                        if (n <= 0) break
                        total += n
                        if (total > 8 * 1024 * 1024) break
                        buf.write(tmp, 0, n)
                    }
                    return buf.toByteArray()
                }
                entry = zin.nextEntry
            }
        }
        return null
    }
}
