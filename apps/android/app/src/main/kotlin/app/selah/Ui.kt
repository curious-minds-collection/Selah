package app.selah

import android.Manifest
import android.app.TimePickerDialog
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import java.time.LocalTime
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.unit.Velocity
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.ui.draw.alpha
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Text
import androidx.compose.animation.core.FastOutLinearInEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onSizeChanged
import kotlinx.coroutines.launch
import kotlin.math.abs
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import app.selah.core.ThemeId
import app.selah.core.Verse
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.util.Locale

class Palette(val background: Color, val text: Color, val secondary: Color, val accent: Color, val card: Color)

fun hex(s: String): Color = Color(android.graphics.Color.parseColor(s))

fun AppState.palette(): Palette {
    val c = tokens.colors(theme)
    return Palette(hex(c.background), hex(c.text), hex(c.secondaryText), hex(c.accent),
        if (theme == ThemeId.CharcoalDark) hex("#2A2A2D") else Color.White.copy(alpha = 0.55f))
}

private fun chip(day: LocalDate) = "${day.month.getDisplayName(TextStyle.SHORT, Locale.ENGLISH).uppercase()} ${day.dayOfMonth}"

@Composable
fun SelahRoot(state: AppState, modifier: Modifier = Modifier, activity: android.app.Activity? = null) {
    val p = state.palette()
    if (ExtrasConfig.BASE_URL != null) {
        androidx.compose.runtime.LaunchedEffect(state.today, state.verse.id) {
            kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) { state.loadExtras(state.today) }
        }
    }
    if (state.showAccount) AccountDialog(state, p, activity)
    if (state.showPaywall) state.billing?.let { PaywallDialog(state, it, p, activity) }
    var tab by remember { mutableIntStateOf(0) }
    Column(modifier.fillMaxSize().background(p.background)) {
        Box(Modifier.weight(1f)) {
            when (tab) {
                0 -> TodayScreen(state, p) { tab = 2 }
                1 -> SavedScreen(state, p)
                else -> ArchiveScreen(state, p)
            }
        }
        NavigationBar(containerColor = p.background) {
            val colors = NavigationBarItemDefaults.colors(
                selectedIconColor = p.text, selectedTextColor = p.text,
                unselectedIconColor = p.secondary, unselectedTextColor = p.secondary,
                indicatorColor = p.secondary.copy(alpha = 0.15f))
            NavigationBarItem(tab == 0, { tab = 0 }, { Icon(Icons.Filled.WbSunny, null) }, label = { Text("Today") }, colors = colors)
            NavigationBarItem(tab == 1, { tab = 1 }, { Icon(Icons.Filled.Favorite, null) }, label = { Text("Saved") }, colors = colors)
            NavigationBarItem(tab == 2, { tab = 2 }, { Icon(Icons.Filled.CalendarMonth, null) }, label = { Text("Archive") }, colors = colors)
        }
    }
}

@Composable
fun TodayScreen(state: AppState, p: Palette, openArchive: () -> Unit) {
    val verse = state.verse
    val context = LocalContext.current
    var themeMenu by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    var dragY by remember { mutableFloatStateOf(0f) }
    var pageH by remember { mutableFloatStateOf(1600f) }
    val settle = spring<Float>(dampingRatio = 0.86f, stiffness = Spring.StiffnessMediumLow)
    // Slide the current verse off, then bring the next one in from the opposite edge, like a short-video feed.
    suspend fun page(delta: Int) {
        val exit = if (delta > 0) -pageH else pageH
        animate(dragY, exit, animationSpec = tween(180, easing = FastOutLinearInEasing)) { v, _ -> dragY = v }
        state.step(delta)
        dragY = -exit
        animate(-exit, 0f, animationSpec = settle) { v, _ -> dragY = v }
    }
    // Only the scroll distance the verse could not absorb follows the finger, so long verses still scroll normally.
    val swipe = remember {
        object : NestedScrollConnection {
            var leftover = 0f
            private fun allowed(dir: Int) = if (dir > 0) state.canGoForward else state.canGoBack
            override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource): Offset {
                leftover += available.y
                dragY = if (allowed(if (leftover < 0) 1 else -1)) leftover else leftover * 0.2f
                return Offset.Zero
            }
            override suspend fun onPostFling(consumed: Velocity, available: Velocity): Velocity {
                val dir = if (leftover < 0) 1 else -1
                val travelled = abs(leftover) > pageH * 0.2f || (abs(available.y) > 1500f && abs(leftover) > 40f)
                leftover = 0f
                if (travelled && allowed(dir)) page(dir) else animate(dragY, 0f, animationSpec = settle) { v, _ -> dragY = v }
                return Velocity.Zero
            }
        }
    }
    Column(Modifier.fillMaxSize().nestedScroll(swipe)) {
        Column(
            Modifier.weight(1f).clipToBounds().onSizeChanged { pageH = it.height.toFloat() }
                .graphicsLayer { translationY = dragY; alpha = 1f - minOf(abs(dragY) / pageH, 1f) * 0.6f }
                .verticalScroll(rememberScrollState()).padding(horizontal = 28.dp, vertical = 16.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(20.dp),
        ) {
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Text("SELAH", fontFamily = FontFamily.Serif, fontSize = 26.sp, letterSpacing = 5.sp, color = p.text)
                IconButton({ state.showAccount = true }, Modifier.align(Alignment.CenterEnd).size(40.dp)) {
                    Avatar(state.account, 32.dp, p, if (state.account.isSignedIn) "Account" else "Sign in (optional)")
                }
            }
            Text("TODAY • " + state.today.format(DateTimeFormatter.ofPattern("EEEE, MMMM d", Locale.ENGLISH)).uppercase(),
                fontSize = 13.sp, letterSpacing = 1.5.sp, color = p.secondary)
            state.artwork()?.let {
                Image(it, null, Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)), contentScale = ContentScale.FillWidth)
            }
            Text(state.verseText, fontFamily = FontFamily.Serif, fontSize = 28.sp, lineHeight = 40.sp,
                textAlign = TextAlign.Center, color = p.text)
            Text(verse.reference.uppercase(), fontSize = 15.sp, letterSpacing = 1.8.sp, color = p.secondary)
            Box(Modifier.size(width = 64.dp, height = 1.dp).background(p.accent.copy(alpha = 0.4f)))
            state.extras?.explainer?.takeIf { state.viewOffset == 0 }?.let {
                Text(it, fontSize = 17.sp, lineHeight = 24.sp, textAlign = TextAlign.Center, color = p.secondary)
            }
        }
        FreeProgress(state, p) { scope.launch { page(it) } }
        HorizontalDivider(color = p.secondary.copy(alpha = 0.2f))
        Row(Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 6.dp), horizontalArrangement = Arrangement.SpaceBetween) {
            IconButton({ state.toggleFavorite() }) {
                Icon(if (state.isFavorite) Icons.Filled.Favorite else Icons.Filled.FavoriteBorder,
                    if (state.isFavorite) "Remove from saved" else "Save verse", tint = if (state.isFavorite) p.accent else p.secondary)
            }
            IconButton(openArchive) { Icon(Icons.Filled.CalendarMonth, "History", tint = p.secondary) }
            IconButton({ shareVerse(context, state.verseText, verse.reference, p, state.artwork()) }) { Icon(Icons.Filled.Share, "Share verse", tint = p.secondary) }
            Box {
                IconButton({ themeMenu = true }) { Icon(Icons.Filled.Palette, "Theme", tint = p.secondary) }
                DropdownMenu(themeMenu, { themeMenu = false }) {
                    ThemeId.entries.forEach { id ->
                        val locked = !state.tokens.colors(id).free && !state.isSupporter
                        DropdownMenuItem(
                            text = { Text(id.title + if (state.theme == id) "  ✓" else "") },
                            trailingIcon = { if (locked) Icon(Icons.Filled.Lock, null, Modifier.size(16.dp)) },
                            onClick = { themeMenu = false; state.select(id) })
                    }
                }
            }
        }
    }
}

@Composable
private fun FreeProgress(state: AppState, p: Palette, onStep: (Int) -> Unit) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 28.dp, vertical = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.fillMaxWidth().height(10.dp).clip(CircleShape).background(p.accent.copy(alpha = 0.35f))) {
            Box(Modifier.fillMaxHeight().fillMaxWidth(state.position / FREE_MONTHLY_VERSES.toFloat())
                .clip(CircleShape).background(p.secondary.copy(alpha = 0.75f)))
        }
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
            IconButton({ onStep(-1) }, enabled = state.canGoBack, modifier = Modifier.size(32.dp).alpha(if (state.canGoBack) 0.8f else 0.25f)) {
                Icon(Icons.Filled.KeyboardArrowUp, "Previous verse", tint = p.secondary)
            }
            Text("${state.position} of $FREE_MONTHLY_VERSES free verses this month", fontSize = 13.sp, letterSpacing = 1.sp,
                color = p.secondary, modifier = Modifier.padding(horizontal = 8.dp))
            IconButton({ onStep(1) }, enabled = state.canGoForward, modifier = Modifier.size(32.dp).alpha(if (state.canGoForward) 0.8f else 0.25f)) {
                Icon(Icons.Filled.KeyboardArrowDown, "Next verse", tint = p.secondary)
            }
        }
    }
}

@Composable
private fun VerseCard(chip: String?, verse: Verse, state: AppState, p: Palette, favorite: Boolean?) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(p.card).padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            if (chip != null) Text(chip, fontSize = 13.sp, color = p.accent,
                modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(p.accent.copy(alpha = 0.15f)).padding(horizontal = 10.dp, vertical = 4.dp))
            Spacer(Modifier.weight(1f))
            if (favorite == true) IconButton({ state.toggleFavorite(verse.id) }) {
                Icon(Icons.Filled.Favorite, "Remove from saved", tint = p.accent)
            }
        }
        Text("“${verse.text(state.translation)}”", fontFamily = FontFamily.Serif, fontSize = 21.sp, color = p.text)
        HorizontalDivider(color = p.secondary.copy(alpha = 0.2f))
        Text("${verse.reference}  •  ${state.translationName}", fontSize = 14.sp, color = p.secondary)
    }
}

@Composable
fun SavedScreen(state: AppState, p: Palette) {
    Column(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxWidth().padding(top = 24.dp, bottom = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text("Saved Verses", fontFamily = FontFamily.Serif, fontSize = 30.sp, color = p.text)
            Text("Your peaceful collection", fontSize = 17.sp, color = p.secondary)
        }
        HorizontalDivider(color = p.secondary.copy(alpha = 0.2f))
        LazyColumn(Modifier.weight(1f), contentPadding = androidx.compose.foundation.layout.PaddingValues(18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            if (state.favoriteIds.isEmpty()) item {
                Text("Tap the heart on any verse to keep it here.", color = p.secondary, modifier = Modifier.padding(top = 48.dp))
            }
            items(state.favoriteIds.toList()) { id ->
                state.library.verse(id)?.let { v ->
                    val day = state.history.days().firstOrNull { state.history.verseId(LocalDate.parse(it)) == v.id }
                    VerseCard(day?.let { chip(LocalDate.parse(it)) }, v, state, p, true)
                }
            }
        }
        ThemesRow(state, p)
        SettingsRow(state, p)
    }
}

@Composable
private fun ThemesRow(state: AppState, p: Palette) {
    HorizontalDivider(color = p.secondary.copy(alpha = 0.2f))
    Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("THEMES", fontSize = 13.sp, letterSpacing = 1.5.sp, color = p.secondary)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
            ThemeId.entries.forEach { id ->
                val c = state.tokens.colors(id)
                val locked = !c.free && !state.isSupporter
                Column(Modifier.clickable { state.select(id) }, horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(Modifier.size(52.dp).clip(CircleShape).background(hex(c.background))
                        .then(Modifier.padding(0.dp)), contentAlignment = Alignment.Center) {
                        if (state.theme == id) Text("✓", color = hex(c.secondaryText), fontSize = 18.sp)
                        else if (locked) Icon(Icons.Filled.Lock, "Supporter only", Modifier.size(16.dp), tint = hex(c.secondaryText))
                    }
                    Text(id.title, fontSize = 14.sp, color = p.text)
                }
            }
        }
    }
}

@Composable
private fun SettingsRow(state: AppState, p: Palette) {
    val inOrder = state.mode is app.selah.core.ReadingMode.InOrder
    Column(Modifier.fillMaxWidth().padding(start = 18.dp, end = 18.dp, bottom = 12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Pill("Curated", !inOrder, p) { state.setInOrder(false) }
            Pill("Sequential", inOrder, p) { state.setInOrder(true) }
            Spacer(Modifier.weight(1f))
            Pill("WEB", state.translation == "web", p) { state.chooseTranslation("web") }
            Pill("KJV", state.translation == "kjv", p) { state.chooseTranslation("kjv") }
        }
        Text(if (inOrder) "Sequential: one verse forward each day, in Bible order." else "Curated: a varied verse each day.",
            fontSize = 12.sp, color = p.secondary)
        ReminderRow(state, p)
        Text("Supporter features • Offline & private", fontSize = 14.sp, color = p.secondary,
            modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
    }
}

@Composable
private fun ReminderRow(state: AppState, p: Palette) {
    val context = LocalContext.current
    // Asks for notification permission only when the user turns reminders on; a denial simply leaves them off.
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        state.setNotifications(granted)
    }
    val time = LocalTime.of(state.notifyMinutes / 60, state.notifyMinutes % 60)
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Pill(if (state.notificationsOn) "Morning reminder: on" else "Morning reminder: off", state.notificationsOn, p) {
            if (state.notificationsOn) state.setNotifications(false)
            else if (Build.VERSION.SDK_INT >= 33 &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
                permission.launch(Manifest.permission.POST_NOTIFICATIONS)
            else state.setNotifications(true)
        }
        if (state.notificationsOn) Pill(time.format(DateTimeFormatter.ofPattern("h:mm a", Locale.ENGLISH)), false, p) {
            TimePickerDialog(context, { _, h, m -> state.chooseNotifyMinutes(h * 60 + m) }, time.hour, time.minute, false).show()
        }
    }
}

@Composable
private fun Pill(label: String, selected: Boolean, p: Palette, onClick: () -> Unit) {
    Text(label, fontSize = 13.sp, color = if (selected) p.background else p.text,
        modifier = Modifier.clip(CircleShape).background(if (selected) p.text else p.secondary.copy(alpha = 0.15f))
            .clickable(onClick = onClick).padding(horizontal = 12.dp, vertical = 6.dp))
}

@Composable
fun ArchiveScreen(state: AppState, p: Palette) {
    Column(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxWidth().padding(top = 24.dp, bottom = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text("Archive", fontFamily = FontFamily.Serif, fontSize = 30.sp, color = p.text)
            Text("Verses from days gone by", fontSize = 17.sp, color = p.secondary)
        }
        HorizontalDivider(color = p.secondary.copy(alpha = 0.2f))
        if (state.isSupporter) {
            LazyColumn(contentPadding = androidx.compose.foundation.layout.PaddingValues(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                items((1..30).toList()) { n ->
                    val day = state.today.minusDays(n.toLong())
                    VerseCard(chip(day), state.verseOn(day), state, p, null)
                }
            }
        } else {
            Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                Icon(Icons.Filled.Lock, null, tint = p.secondary)
                Spacer(Modifier.height(8.dp))
                Text("The archive is a Supporter feature", fontFamily = FontFamily.Serif, color = p.secondary)
                Text("Today’s verse is always free, offline, and ad-free.", fontSize = 14.sp, color = p.secondary)
                Spacer(Modifier.height(12.dp))
                Pill("Unlock Supporter", true, p) { state.showPaywall = true }
            }
        }
    }
}

@Composable
private fun PaywallDialog(state: AppState, billing: SupporterBilling, p: Palette, activity: android.app.Activity?) {
    if (billing.owned) { state.showPaywall = false; return }
    androidx.compose.material3.AlertDialog(
        onDismissRequest = { state.showPaywall = false },
        containerColor = p.background,
        title = { Text("Selah Supporter", fontFamily = FontFamily.Serif, color = p.text) },
        text = {
            Text("One-time purchase. Unlocks the archive, Warm Sepia and Charcoal Dark themes, and past explainers. " +
                "Today’s verse stays free, offline, and ad-free.", color = p.secondary)
        },
        confirmButton = {
            androidx.compose.material3.TextButton(onClick = { activity?.let(billing::purchase) }) {
                Text(billing.price?.let { "Unlock for $it" } ?: "Unlock", color = p.text)
            }
        },
        dismissButton = {
            Row {
                androidx.compose.material3.TextButton(onClick = billing::restore) { Text("Restore", color = p.secondary) }
                androidx.compose.material3.TextButton(onClick = { state.showPaywall = false }) { Text("Not now", color = p.secondary) }
            }
        },
    )
}
