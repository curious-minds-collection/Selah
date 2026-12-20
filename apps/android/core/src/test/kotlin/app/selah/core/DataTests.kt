package app.selah.core

import java.io.File
import java.nio.file.Files
import java.time.LocalDate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class DataTests {
    private val root = File(System.getProperty("selah.repoRoot"))
    private val library = VerseLibrary.fromDirectory(File(root, "packages/verses"))

    @Test
    fun tokensLoadThreeThemesWithOnlyLightPaperFree() {
        val tokens = DesignTokens.parse(File(root, "packages/tokens/tokens.json").readText())
        assertEquals(3, ThemeId.entries.size)
        assertTrue(tokens.colors(ThemeId.LightPaper).free)
        assertFalse(tokens.colors(ThemeId.WarmSepia).free)
        assertFalse(tokens.colors(ThemeId.CharcoalDark).free)
        assertEquals("#F7F5EF", tokens.colors(ThemeId.LightPaper).background)
        assertNotNull(tokens.typography.scale["verse"])
        assertEquals(ThemeId.LightPaper, ThemeId.fromKey("bogus"))
    }

    @Test
    fun backgroundsExistOnDiskAndPickIsStable() {
        val manifest = BackgroundManifest.parse(File(root, "packages/backgrounds/manifest.json").readText())
        for (b in manifest.backgrounds) assertTrue(File(root, "packages/backgrounds/${b.file}").exists(), b.file)
        val verse = library.verse("psa-46-10")!!
        assertEquals(manifest.pick(verse, 100)?.id, manifest.pick(verse, 100)?.id)
        assertNotNull(manifest.pick(verse, -5))
    }

    @Test
    fun favoritesToggleAndPersist() {
        val f = Files.createTempFile("fav", ".json").toFile().also { it.delete() }
        val s = FavoritesStore(f)
        assertTrue(s.toggle("a"))
        assertTrue(s.toggle("b"))
        assertEquals(listOf("b", "a"), s.all())
        assertFalse(s.toggle("a"))
        assertEquals(listOf("b"), FavoritesStore(f).all())
    }

    @Test
    fun historyKeepsFirstVersePerDay() {
        val f = Files.createTempFile("hist", ".json").toFile().also { it.delete() }
        val s = HistoryStore(f)
        val day = LocalDate.of(2026, 12, 20)
        s.record(day, "psa-46-10")
        s.record(day, "psa-23-1")
        assertEquals("psa-46-10", HistoryStore(f).verseId(day))
        assertNull(HistoryStore(f).verseId(day.plusDays(1)))
    }

    @Test
    fun corruptStoresFallBackToEmpty() {
        val f = Files.createTempFile("bad", ".json").toFile()
        f.writeText("{not json")
        assertEquals(emptyList(), FavoritesStore(f).all())
        assertEquals(emptyList(), HistoryStore(f).days())
    }
}
