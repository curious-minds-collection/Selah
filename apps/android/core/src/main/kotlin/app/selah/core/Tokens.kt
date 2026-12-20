package app.selah.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

enum class ThemeId(val key: String, val title: String) {
    LightPaper("lightPaper", "Light Paper"),
    WarmSepia("warmSepia", "Warm Sepia"),
    CharcoalDark("charcoalDark", "Charcoal Dark");

    companion object {
        fun fromKey(key: String?): ThemeId = entries.firstOrNull { it.key == key } ?: LightPaper
    }
}

@Serializable
data class ThemeColors(
    val background: String,
    val text: String,
    val secondaryText: String,
    val accent: String,
    val free: Boolean,
)

@Serializable
data class TypeStyle(val size: Double, val lineHeight: Double, val letterSpacing: Double = 0.0)

@Serializable
data class Typography(val scale: Map<String, TypeStyle>)

/** Shared with iOS via packages/tokens/tokens.json. */
@Serializable
data class DesignTokens(val themes: Map<String, ThemeColors>, val typography: Typography) {
    fun colors(id: ThemeId): ThemeColors = themes.getValue(id.key)

    companion object {
        fun parse(json: String): DesignTokens =
            Json { ignoreUnknownKeys = true }.decodeFromString(serializer(), json)
    }
}

@Serializable
data class Background(val id: String, val file: String, val tags: List<String>)

/** Bundled calm artwork (packages/backgrounds). Works offline; online art is an optional extra. */
@Serializable
data class BackgroundManifest(val backgrounds: List<Background>) {
    /** Prefers images sharing a tag with the verse, then rotates by day so it stays stable all day. */
    fun pick(verse: Verse, ordinal: Long): Background? {
        if (backgrounds.isEmpty()) return null
        val tagged = backgrounds.filter { b -> b.tags.any { it in verse.tags } }
        val pool = tagged.ifEmpty { backgrounds }
        return pool[Math.floorMod(ordinal, pool.size.toLong()).toInt()]
    }

    companion object {
        fun parse(json: String): BackgroundManifest =
            Json { ignoreUnknownKeys = true }.decodeFromString(serializer(), json)
    }
}
