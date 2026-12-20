package app.selah.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class CoreTests {
    private val root = File(System.getProperty("selah.repoRoot"))
    private val versesDir = File(root, "packages/verses")
    private val library = VerseLibrary.fromDirectory(versesDir)
    private val fixture = Json.parseToJsonElement(File(versesDir, "tests/fixtures/picker_cases.json").readText()).jsonObject

    @Test
    fun goldenFixtureMatchesSwift() {
        assertEquals(fixture["verseCount"]!!.jsonPrimitive.int, library.curated.size)
        for (c in fixture["cases"]!!.jsonArray) {
            val o = c.jsonObject
            val date = LocalDate.parse(o["date"]!!.jsonPrimitive.content)
            assertEquals(o["index"]!!.jsonPrimitive.int, VersePicker.index(date, library.curated.size), "index $date")
            assertEquals(o["id"]!!.jsonPrimitive.content, VersePicker.verse(date, library).id, "id $date")
        }
    }

    @Test
    fun canonicalOrderMatchesFixture() {
        val expected = fixture["canonicalOrder"]!!.jsonArray.map { it.jsonPrimitive.content }
        assertEquals(expected, library.canonical.map { it.id })
    }

    @Test
    fun ordinalAnchors() {
        assertEquals(1L, VersePicker.ordinal(LocalDate.of(1, 1, 1)))
        assertEquals(719_163L, VersePicker.ordinal(LocalDate.of(1970, 1, 1)))
    }

    @Test
    fun dstTransitionDaysAreStable() {
        val zone = ZoneId.of("America/Denver")
        // Spring forward 2026-03-08 and fall back 2026-11-01: every hour of the day maps to one verse.
        for (day in listOf(LocalDate.of(2026, 3, 8), LocalDate.of(2026, 11, 1))) {
            val expected = VersePicker.verse(day, library)
            for (hour in 0..23) {
                val z = ZonedDateTime.of(day.year, day.monthValue, day.dayOfMonth, hour, 30, 0, 0, zone)
                if (z.toLocalDate() != day) continue
                assertEquals(expected.id, VersePicker.verse(z.toInstant(), zone, library).id, "$day $hour")
            }
        }
    }

    @Test
    fun sameInstantDiffersOnlyByLocalDate() {
        val instant = Instant.parse("2026-06-15T03:30:00Z")
        val tokyo = VersePicker.localDate(instant, ZoneId.of("Asia/Tokyo"))
        val la = VersePicker.localDate(instant, ZoneId.of("America/Los_Angeles"))
        assertEquals(LocalDate.of(2026, 6, 15), tokyo)
        assertEquals(LocalDate.of(2026, 6, 14), la)
    }

    @Test
    fun consecutiveDaysCycleThroughPlan() {
        val start = LocalDate.of(2026, 1, 1)
        val ids = (0 until library.curated.size).map { VersePicker.verse(start.plusDays(it.toLong()), library).id }
        assertEquals(library.curated.size, ids.toSet().size)
        assertEquals(VersePicker.verse(start, library).id, VersePicker.verse(start.plusDays(library.curated.size.toLong()), library).id)
    }

    @Test
    fun inOrderModeWalksCanonicalAndWraps() {
        val start = LocalDate.of(2026, 5, 1)
        val mode = ReadingMode.InOrder(start)
        assertEquals(library.canonical[0].id, mode.verse(start, library).id)
        assertEquals(library.canonical[1].id, mode.verse(start.plusDays(1), library).id)
        assertEquals(library.canonical[0].id, mode.verse(start.plusDays(library.canonical.size.toLong()), library).id)
        assertEquals(library.canonical.last().id, mode.verse(start.minusDays(1), library).id)
    }

    @Test
    fun everyVerseHasWebAndFallbackWorks() {
        for (v in library.canonical) assertTrue(v.text("web").isNotBlank(), v.id)
        assertEquals(library.curated[0].text("web"), library.curated[0].text("nonexistent"))
    }

    @Test
    fun kjvWithoutWebIsRejected() {
        val kjv = """{"translation":"kjv","code":"gen","book":"Genesis","bookNumber":1,"verses":[{"chapter":1,"verse":1,"text":"x"}]}"""
        val web = """{"translation":"web","code":"psa","book":"Psalms","bookNumber":19,"verses":[{"chapter":1,"verse":1,"text":"y"}]}"""
        assertFailsWith<LibraryException.MissingWeb> { VerseLibrary(listOf(web, kjv), """{"verses":[]}""") }
    }

    @Test
    fun unknownPlanVerseIsRejected() {
        val web = """{"translation":"web","code":"psa","book":"Psalms","bookNumber":19,"verses":[{"chapter":1,"verse":1,"text":"y"}]}"""
        assertFailsWith<LibraryException.UnknownPlanVerse> { VerseLibrary(listOf(web), """{"verses":[{"id":"zzz-1-1"}]}""") }
    }

    @Test
    fun planCarriesTagsAndLookupWorks() {
        assertNotNull(library.verse("psa-46-10"))
        assertTrue(library.curated.first().tags.isNotEmpty())
    }
}
