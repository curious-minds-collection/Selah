package app.selah

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.SideEffect
import app.selah.core.ThemeId
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.ui.Modifier

class MainActivity : ComponentActivity() {
    private lateinit var state: AppState

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        state = AppState(applicationContext)
        Reminders.sync(applicationContext)
        setContent {
            // Light icons on Charcoal Dark, dark icons on the light themes.
            val bars = if (state.theme == ThemeId.CharcoalDark) SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
            else SystemBarStyle.light(android.graphics.Color.TRANSPARENT, android.graphics.Color.TRANSPARENT)
            SideEffect { enableEdgeToEdge(statusBarStyle = bars, navigationBarStyle = bars) }
            SelahRoot(state, Modifier.safeDrawingPadding(), this)
        }
    }

    override fun onResume() {
        super.onResume()
        state.refreshDay()
        state.billing?.refresh()
    }
}
