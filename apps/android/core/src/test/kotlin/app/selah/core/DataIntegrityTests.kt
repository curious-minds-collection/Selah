package app.selah.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Content gate for packages/verses and packages/backgrounds. Runs in Android CI, which triggers on
 * changes to either package, so a bad verse, plan entry or tag fails before it ships.
 * Mirrors book.schema.json (no JSON-schema library needed).
 */
class DataIntegrityTests {
    private val root = File(System.getProperty("selah.repoRoot"))
    private val verses = File(root, "packages/verses")

    private fun bookFiles(): List<Pair<String, File>> = File(verses, "text").listFiles { f -> f.isDirectory }.orEmpty()
        .flatMap { dir -> dir.listFiles { f -> f.extension == "json" }.orEmpty().map { dir.name to it } }

    private fun parse(f: File): JsonObject = Json.parseToJsonElement(f.readText()).jsonObject

    @Test
    fun everyBookFileMatchesSchema() {
        val files = bookFiles()
        assertTrue(files.isNotEmpty())
        for ((dir, f) in files) {
            val n = "${dir}/${f.name}"
            val o = parse(f)
            assertEquals(setOf("translation", "code", "book", "bookNumber", "verses"), o.keys, "$n keys")
            assertEquals(dir, o.getValue("translation").jsonPrimitive.content, "$n translation must match folder")
            assertTrue(dir in setOf("web", "kjv"), "$n unknown translation")
            assertTrue(Regex("^[a-z0-9]{3}$").matches(o.getValue("code").jsonPrimitive.content), "$n code")
            assertTrue(o.getValue("book").jsonPrimitive.content.isNotBlank(), "$n book")
            val num = o.getValue("bookNumber").jsonPrimitive.int
            assertTrue(num in 1..66, "$n bookNumber")
            assertTrue(f.name.startsWith("%02d-".format(num)), "$n filename must start with the book number")

            val list: JsonArray = o.getValue("verses").jsonArray
            assertTrue(list.isNotEmpty(), "$n has no verses")
            var prev = 0 to 0
            for (e in list) {
                val v = e.jsonObject
                assertEquals(setOf("chapter", "verse", "text"), v.keys, "$n verse keys")
                val cur = v.getValue("chapter").jsonPrimitive.int to v.getValue("verse").jsonPrimitive.int
                assertTrue(cur.first >= 1 && cur.second >= 1, "$n $cur must be >= 1")
                assertTrue(v.getValue("text").jsonPrimitive.content.isNotBlank(), "$n $cur blank text")
                assertTrue(cur.first > prev.first || (cur.first == prev.first && cur.second > prev.second),
                    "$n $cur out of canonical order or duplicated")
                prev = cur
            }
        }
    }

    private fun ids(translation: String): Set<String> = bookFiles().filter { it.first == translation }.flatMap { (_, f) ->
        val o = parse(f)
        o.getValue("verses").jsonArray.map {
            val v = it.jsonObject
            "${o.getValue("code").jsonPrimitive.content}-${v.getValue("chapter").jsonPrimitive.int}-${v.getValue("verse").jsonPrimitive.int}"
        }
    }.toSet()

    @Test
    fun webAndKjvCoverTheSameVerses() {
        assertEquals(ids("web"), ids("kjv"), "WEB and KJV verse sets must match")
    }

    @Test
    fun planIsUniqueFullyCoveredAndTagged() {
        val plan = parse(File(verses, "plans/daily-curated.json")).getValue("verses").jsonArray.map { it.jsonObject }
        val planIds = plan.map { it.getValue("id").jsonPrimitive.content }
        assertEquals(planIds.size, planIds.toSet().size, "duplicate ids in daily plan")
        for (id in planIds) {
            assertTrue(id in ids("web"), "plan id $id missing from WEB")
            assertTrue(id in ids("kjv"), "plan id $id missing from KJV")
        }
        for (e in plan) assertTrue(e["tags"]?.jsonArray?.isNotEmpty() == true, "plan id ${e["id"]} needs at least one tag")
    }

    @Test
    fun everyPlanTagHasABackgroundAndEveryVerseGetsTaggedArt() {
        val manifest = BackgroundManifest.parse(File(root, "packages/backgrounds/manifest.json").readText())
        assertEquals(manifest.backgrounds.size, manifest.backgrounds.map { it.id }.toSet().size, "duplicate background ids")
        for (b in manifest.backgrounds) {
            assertTrue(b.tags.isNotEmpty() && b.tags.all { it.isNotBlank() }, "background ${b.id} needs tags")
            assertTrue(File(root, "packages/backgrounds/${b.file}").exists(), "missing image ${b.file}")
        }
        val library = VerseLibrary.fromDirectory(verses)
        val artTags = manifest.backgrounds.flatMap { it.tags }.toSet()
        for (v in library.curated) {
            assertTrue(v.tags.any { it in artTags }, "verse ${v.id} tags ${v.tags} match no background; add a background with one of them")
        }
    }
}
