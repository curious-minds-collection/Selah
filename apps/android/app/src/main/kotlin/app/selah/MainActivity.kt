package app.selah

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.ui.Modifier

class MainActivity : ComponentActivity() {
    private lateinit var state: AppState

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        state = AppState(applicationContext)
        Reminders.sync(applicationContext)
        setContent { SelahRoot(state, Modifier.safeDrawingPadding(), this) }
    }

    override fun onResume() {
        super.onResume()
        state.refreshDay()
        state.billing?.refresh()
    }
}
