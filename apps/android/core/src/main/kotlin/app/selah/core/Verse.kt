package app.selah.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File

data class Verse(
    val id: String,
    val reference: String,
    val book: String = "",
    val bookNumber: Int = 0,
    val chapter: Int = 0,
    val verse: Int = 0,
    val text: Map<String, String>,
    val tags: List<String> = emptyList(),
) {
    /** Falls back to WEB (always present) when the requested translation is missing. */
    fun text(translation: String): String = text[translation] ?: text["web"] ?: ""
}

sealed class LibraryException(message: String) : Exception(message) {
    class MissingWeb(id: String) : LibraryException("KJV verse without WEB text: $id")
    class UnknownPlanVerse(id: String) : LibraryException("Plan references unknown verse: $id")
    class Empty : LibraryException("Verse library is empty")
}

@Serializable
internal data class BookFile(
    val translation: String,
    val code: String,
    val book: String,
    val bookNumber: Int,
    val verses: List<Entry>,
) {
    @Serializable
    data class Entry(val chapter: Int, val verse: Int, val text: String)
}

@Serializable
internal data class PlanFile(val verses: List<Entry>) {
    @Serializable
    data class Entry(val id: String, val tags: List<String>? = null)
}

/**
 * Bible text lives in packages/verses/text/<translation>/<NN>-<book>.json and the curated
 * daily order in plans/daily-curated.json, so adding verses never touches code.
 */
class VerseLibrary(bookFiles: List<String>, planFile: String) {
    /** Every verse in canonical order (book, chapter, verse): used by in-order readers. */
    val canonical: List<Verse>

    /** Verses in the curated plan's order: used by the default daily pick. */
    val curated: List<Verse>

    init {
        val json = Json { ignoreUnknownKeys = true }
        val books = bookFiles.map { json.decodeFromString<BookFile>(it) }
        val plan = json.decodeFromString<PlanFile>(planFile)

        val byId = LinkedHashMap<String, Verse>()
        for (b in books.filter { it.translation == "web" }) for (e in b.verses) {
            val id = "${b.code}-${e.chapter}-${e.verse}"
            byId[id] = Verse(id, "${b.book} ${e.chapter}:${e.verse}", b.book, b.bookNumber,
                e.chapter, e.verse, mapOf("web" to e.text))
        }
        for (b in books.filter { it.translation != "web" }) for (e in b.verses) {
            val id = "${b.code}-${e.chapter}-${e.verse}"
            val v = byId[id] ?: throw LibraryException.MissingWeb(id)
            byId[id] = v.copy(text = v.text + (b.translation to e.text))
        }

        canonical = byId.values.sortedWith(compareBy({ it.bookNumber }, { it.chapter }, { it.verse }))
        if (canonical.isEmpty()) throw LibraryException.Empty()

        val ordered = plan.verses.map { entry ->
            val v = byId[entry.id] ?: throw LibraryException.UnknownPlanVerse(entry.id)
            v.copy(tags = entry.tags ?: emptyList())
        }
        curated = ordered.ifEmpty { canonical }
    }

    fun verse(id: String): Verse? = curated.firstOrNull { it.id == id } ?: canonical.firstOrNull { it.id == id }

    companion object {
        /** Reads every JSON under `text/<translation>/` plus `plans/daily-curated.json` under [directory] (the verses package folder). */
        fun fromDirectory(directory: File): VerseLibrary {
            val files = File(directory, "text").listFiles { f -> f.isDirectory }.orEmpty()
                .sortedBy { it.name }
                .flatMap { dir -> dir.listFiles { f -> f.extension == "json" }.orEmpty().sortedBy { it.name } }
                .map { it.readText() }
            return VerseLibrary(files, File(directory, "plans/daily-curated.json").readText())
        }
    }
}
