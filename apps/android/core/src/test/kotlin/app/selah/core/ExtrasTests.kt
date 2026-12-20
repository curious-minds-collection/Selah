package app.selah.core

import java.io.File
import java.nio.file.Files
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class ExtrasTests {
    private val payload = """{"explainer":"A gentle reminder.","imageURL":"https://cdn.example/a.jpg"}"""
    private fun tmp(): File = Files.createTempDirectory("extras").toFile()

    @Test
    fun offlineWithNoCacheIsNullNotAnError() {
        val s = ExtrasService("https://cdn.example", tmp()) { throw java.io.IOException("offline") }
        assertNull(s.load("2026-12-20"))
    }

    @Test
    fun fetchesOnceThenServesCacheOffline() {
        val dir = tmp()
        val first = ExtrasService("https://cdn.example/", dir) { payload.toByteArray() }.load("2026-12-20")
        assertEquals("A gentle reminder.", first?.explainer)
        assertNotNull(ExtrasService(null, dir).cachedImage("2026-12-20"))
        val offline = ExtrasService("https://cdn.example", dir) { throw java.io.IOException("offline") }
        assertEquals(first, offline.load("2026-12-20"))
    }

    @Test
    fun requestsTheDayUrlAndToleratesImageFailure() {
        val seen = mutableListOf<String>()
        val s = ExtrasService("https://cdn.example", tmp()) { url ->
            seen += url
            if (url.endsWith(".jpg")) throw java.io.IOException("img") else payload.toByteArray()
        }
        assertEquals("A gentle reminder.", s.load("2026-12-20")?.explainer)
        assertEquals("https://cdn.example/extras/2026-12-20.json", seen.first())
    }

    @Test
    fun noBaseUrlMeansNoExtrasAndBadJsonIsIgnored() {
        assertNull(ExtrasService(null, tmp()).load("2026-12-20"))
        assertNull(ExtrasService("https://cdn.example", tmp()) { "{nope".toByteArray() }.load("2026-12-20"))
    }

    @Test
    fun extrasForAnotherVerseAreIgnoredAndNotCached() {
        val dir = tmp()
        val body = """{"verseId":"psa-23-1","explainer":"Shepherd.","imageURL":"https://cdn.example/a.jpg"}"""
        val s = ExtrasService("https://cdn.example", dir) { body.toByteArray() }
        assertNull(s.load("2026-12-20", "jhn-3-16"))
        assertNull(s.cached("2026-12-20"))
        assertNull(s.cachedImage("2026-12-20"))
        assertEquals("Shepherd.", s.load("2026-12-20", "psa-23-1")?.explainer)
        assertNull(s.cached("2026-12-20", "jhn-3-16"))
    }

    @Test
    fun httpErrorsAreSilent() {
        assertNull(ExtrasService("https://cdn.example", tmp()) { error("HTTP 404") }.load("2026-12-20", "jhn-3-16"))
    }
}
