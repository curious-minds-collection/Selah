package app.selah.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/** Optional online extras for one day. Everything is optional so offline simply means "nothing extra". */
@Serializable
data class DailyExtras(val explainer: String? = null, val imageURL: String? = null, val verseId: String? = null) {
    /** Older payloads carry no verseId and are accepted for any verse. */
    fun matches(id: String?) = verseId == null || id == null || verseId == id
}

/**
 * Fetches `<baseUrl>/extras/<YYYY-MM-DD>.json` once per day and caches it (plus the image) on disk.
 * Blocking: call from a background dispatcher. Failures are swallowed: callers get cached data or null, never an error.
 */
class ExtrasService(
    private val baseUrl: String?,
    private val cacheDir: File,
    private val fetch: (String) -> ByteArray = ::httpGet,
) {
    private val json = Json { ignoreUnknownKeys = true }

    init { cacheDir.mkdirs() }

    private fun jsonFile(day: String) = File(cacheDir, "$day.json")

    fun cachedImage(day: String): File? = File(cacheDir, "$day.img").takeIf { it.exists() }

    /** `verseId` is the verse on screen; extras written for a different verse (sequential readers) are ignored. */
    fun cached(day: String, verseId: String? = null): DailyExtras? =
        runCatching { json.decodeFromString<DailyExtras>(jsonFile(day).readText()) }.getOrNull()?.takeIf { it.matches(verseId) }

    fun load(day: String, verseId: String? = null): DailyExtras? {
        cached(day, verseId)?.let { return it }
        val base = baseUrl?.trimEnd('/') ?: return null
        return runCatching {
            val data = fetch("$base/extras/$day.json")
            val extras = json.decodeFromString<DailyExtras>(data.decodeToString())
            if (!extras.matches(verseId)) return null
            extras.imageURL?.let { url -> runCatching { writeAtomic(File(cacheDir, "$day.img"), fetch(url)) } }
            writeAtomic(jsonFile(day), data)
            extras
        }.getOrNull()
    }

    private fun writeAtomic(target: File, bytes: ByteArray) {
        val tmp = File(cacheDir, target.name + ".tmp")
        tmp.writeBytes(bytes)
        if (!tmp.renameTo(target)) { target.delete(); tmp.renameTo(target) }
    }

    private companion object {
        fun httpGet(url: String): ByteArray {
            val c = URL(url).openConnection() as HttpURLConnection
            c.connectTimeout = 5_000
            c.readTimeout = 8_000
            try {
                if (c.responseCode != 200) error("HTTP ${c.responseCode}")
                return c.inputStream.use { it.readBytes() }
            } finally { c.disconnect() }
        }
    }
}
