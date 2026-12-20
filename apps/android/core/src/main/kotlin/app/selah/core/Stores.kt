package app.selah.core

import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.Json
import java.io.File
import java.time.LocalDate

/** Local JSON persistence. A missing or corrupt file reads as empty, never as an error. */
private object JsonFile {
    fun <T> read(file: File, serializer: kotlinx.serialization.KSerializer<T>, empty: T): T =
        runCatching { Json.decodeFromString(serializer, file.readText()) }.getOrDefault(empty)

    fun <T> write(file: File, serializer: kotlinx.serialization.KSerializer<T>, value: T) {
        runCatching {
            file.parentFile?.mkdirs()
            val tmp = File(file.path + ".tmp")
            tmp.writeText(Json.encodeToString(serializer, value))
            if (!tmp.renameTo(file)) { file.writeText(tmp.readText()); tmp.delete() }
        }
    }
}

class FavoritesStore(private val file: File) {
    private val serializer = ListSerializer(String.serializer())
    private var ids: List<String> = JsonFile.read(file, serializer, emptyList())

    @Synchronized fun all(): List<String> = ids
    @Synchronized fun contains(id: String): Boolean = id in ids

    /** Returns true if the verse is now a favorite. Newest first. */
    @Synchronized fun toggle(id: String): Boolean {
        val nowFavorite = id !in ids
        ids = if (nowFavorite) listOf(id) + ids else ids - id
        JsonFile.write(file, serializer, ids)
        return nowFavorite
    }
}

class HistoryStore(private val file: File) {
    private val serializer = MapSerializer(String.serializer(), String.serializer())
    private var entries: Map<String, String> = JsonFile.read(file, serializer, emptyMap())

    /** Keeps the first verse recorded for a day so later mode changes never rewrite history. */
    @Synchronized fun record(day: LocalDate, verseId: String) {
        val key = day.toString()
        if (key in entries) return
        entries = entries + (key to verseId)
        JsonFile.write(file, serializer, entries)
    }

    @Synchronized fun verseId(day: LocalDate): String? = entries[day.toString()]
    @Synchronized fun days(): List<String> = entries.keys.sortedDescending()
}
