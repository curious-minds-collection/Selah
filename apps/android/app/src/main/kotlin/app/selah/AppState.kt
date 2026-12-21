package app.selah

import android.content.Context
import android.graphics.BitmapFactory
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import app.selah.core.BackgroundManifest
import app.selah.core.DesignTokens
import app.selah.core.DailyExtras
import app.selah.core.ExtrasService
import app.selah.core.FavoritesStore
import app.selah.core.HistoryStore
import app.selah.core.ReadingMode
import app.selah.core.ThemeId
import app.selah.core.Verse
import app.selah.core.VersePicker
import app.selah.core.VerseLibrary
import androidx.glance.appwidget.updateAll
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.io.File
import java.time.LocalDate

/**
 * Single switch for all monetization.
 * false: every feature is unlocked and no billing code runs. true: Supporter gating applies via Play Billing.
 */
object Monetization {
    const val PAYMENTS_ENABLED = false
    const val SUPPORTER_PRODUCT_ID = "app.selah.supporter"
}

object ExtrasConfig {
    /** CDN root from BuildConfig (debug = staging, release = production; see app/build.gradle.kts). Blank keeps the app fully offline. */
    val BASE_URL: String? = BuildConfig.EXTRAS_BASE_URL.trim().takeIf { it.startsWith("https://") }
}

class AppState(private val context: Context) {
    val appContext: Context get() = context
    val account = AccountStore(context)
    var showAccount by mutableStateOf(false)
    private val prefs = context.getSharedPreferences("selah", Context.MODE_PRIVATE)
    private val assets = context.assets

    val tokens: DesignTokens = DesignTokens.parse(readAsset("tokens/tokens.json"))
    val backgrounds: BackgroundManifest = BackgroundManifest.parse(readAsset("backgrounds/manifest.json"))
    val library: VerseLibrary = loadLibrary()

    private val dir = File(context.filesDir, "selah")
    private val favorites = FavoritesStore(File(dir, "favorites.json"))
    val history = HistoryStore(File(dir, "history.json"))
    val favoriteIds = mutableStateListOf<String>().also { it.addAll(favorites.all()) }

    var theme by mutableStateOf(ThemeId.fromKey(prefs.getString("theme", null)))
        private set
    var translation by mutableStateOf(prefs.getString("translation", "web") ?: "web")
        private set
    var mode: ReadingMode by mutableStateOf(loadMode())
        private set
    var today: LocalDate by mutableStateOf(LocalDate.now())
        private set

    private val extrasService = ExtrasService(ExtrasConfig.BASE_URL, File(context.cacheDir, "extras"))
    var extras by mutableStateOf<DailyExtras?>(null)
        private set
    private var extrasArt by mutableStateOf<ImageBitmap?>(null)

    var notificationsOn by mutableStateOf(prefs.getBoolean("notifOn", false))
        private set
    var notifyMinutes by mutableStateOf(prefs.getInt("notifMinutes", 8 * 60))
        private set

    /** With payments off, everything is unlocked. */
    val billing: SupporterBilling? = if (Monetization.PAYMENTS_ENABLED) SupporterBilling(context) else null
    val isSupporter: Boolean get() = billing?.owned ?: true
    var showPaywall by mutableStateOf(false)

    init { history.record(today, todayVerse.id) }

    /** Days swiped away from today. The header date never changes; only the verse and progress move. */
    var viewOffset by mutableIntStateOf(0)
    val todayVerse: Verse get() = mode.verse(today, library)
    val verse: Verse get() = mode.verse(today.plusDays(viewOffset.toLong()), library)

    /** 1-based position in this month's free allowance; today sits at its day of the month (31st counts as 30). */
    val basePosition: Int get() = today.dayOfMonth.coerceIn(1, FREE_MONTHLY_VERSES)
    val position: Int get() = basePosition + viewOffset
    val canGoBack: Boolean get() = position > 1
    val canGoForward: Boolean get() = position < FREE_MONTHLY_VERSES

    fun step(delta: Int) {
        if (basePosition + viewOffset + delta in 1..FREE_MONTHLY_VERSES) viewOffset += delta
    }
    val verseText: String get() = verse.text(translation)
    val isFavorite: Boolean get() = verse.id in favoriteIds
    val translationName: String get() = if (translation == "kjv") "King James Version" else "World English Bible"

    fun verseOn(date: LocalDate): Verse = mode.verse(date, library)

    /** Fetches (or reads the cache of) today's extras. Call from a background dispatcher; offline just leaves them empty. */
    fun loadExtras(day: LocalDate) {
        val key = day.toString()
        val loaded = extrasService.load(key, todayVerse.id)
        val art = loaded?.let { extrasService.cachedImage(key) }?.let {
            runCatching { BitmapFactory.decodeFile(it.path)?.asImageBitmap() }.getOrNull()
        }
        if (day == today) { extras = loaded; extrasArt = art }
    }

    fun artwork(): ImageBitmap? {
        if (viewOffset == 0) extrasArt?.let { return it }
        val bg = backgrounds.pick(verse, VersePicker.ordinal(today) + viewOffset) ?: return null
        return runCatching {
            assets.open("backgrounds/${bg.file}").use { BitmapFactory.decodeStream(it)?.asImageBitmap() }
        }.getOrNull()
    }

    fun toggleFavorite(id: String = verse.id) {
        favorites.toggle(id)
        favoriteIds.clear(); favoriteIds.addAll(favorites.all())
    }

    fun select(id: ThemeId): Boolean {
        if (!tokens.colors(id).free && !isSupporter) { showPaywall = true; return false }
        theme = id
        prefs.edit().putString("theme", id.key).apply()
        refreshSurfaces()
        return true
    }

    fun chooseTranslation(code: String) {
        translation = code
        prefs.edit().putString("translation", code).apply()
        refreshSurfaces()
    }

    fun setInOrder(inOrder: Boolean) {
        mode = if (inOrder) ReadingMode.InOrder(today) else ReadingMode.Curated
        prefs.edit().putString("mode", if (inOrder) "inOrder:$today" else "curated").apply()
        refreshSurfaces()
    }

    fun setNotifications(on: Boolean) {
        notificationsOn = on
        prefs.edit().putBoolean("notifOn", on).apply()
        Reminders.sync(context)
    }

    fun chooseNotifyMinutes(minutes: Int) {
        notifyMinutes = minutes
        prefs.edit().putInt("notifMinutes", minutes).apply()
        Reminders.sync(context)
    }

    private fun refreshSurfaces() {
        val app = context.applicationContext
        CoroutineScope(Dispatchers.Default).launch { runCatching { SelahWidget().updateAll(app) } }
    }

    fun refreshDay() {
        val now = LocalDate.now()
        if (now == today) return
        today = now
        viewOffset = 0
        extras = null; extrasArt = null
        history.record(today, verse.id)
    }

    private fun loadMode(): ReadingMode {
        val raw = prefs.getString("mode", "curated") ?: "curated"
        return if (raw.startsWith("inOrder:")) {
            runCatching { ReadingMode.InOrder(LocalDate.parse(raw.removePrefix("inOrder:"))) }.getOrDefault(ReadingMode.Curated)
        } else ReadingMode.Curated
    }

    private fun readAsset(path: String): String = assets.open(path).bufferedReader().use { it.readText() }

    private fun loadLibrary(): VerseLibrary {
        val books = assets.list("verses/text").orEmpty().sorted().flatMap { translation ->
            assets.list("verses/text/$translation").orEmpty().filter { it.endsWith(".json") }.sorted()
                .map { readAsset("verses/text/$translation/$it") }
        }
        return VerseLibrary(books, readAsset("verses/plans/daily-curated.json"))
    }
}

const val FREE_MONTHLY_VERSES = 30
