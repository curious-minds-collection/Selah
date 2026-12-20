package app.selah

import android.content.Context
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.GlanceTheme
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.text.FontFamily
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider

/** Home Screen widget. Reads the bundled verse data directly, so it works offline. */
class SelahWidget : GlanceAppWidget() {
    override val sizeMode = SizeMode.Responsive(setOf(DpSize(110.dp, 110.dp), DpSize(250.dp, 110.dp)))

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val state = AppState(context.applicationContext)
        val p = state.palette()
        val text = state.verseText
        val reference = state.verse.reference.uppercase()
        provideContent {
            GlanceTheme {
                Column(
                    modifier = GlanceModifier.fillMaxSize().background(ColorProvider(p.background)).cornerRadius(24.dp)
                        .padding(14.dp).clickable(actionStartActivity(android.content.Intent(context, MainActivity::class.java))),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Text("SELAH", style = TextStyle(color = ColorProvider(p.secondary), fontSize = 10.sp, fontFamily = FontFamily.Serif))
                    Spacer(GlanceModifier.height(6.dp))
                    Text(text, maxLines = 5, style = TextStyle(color = ColorProvider(p.text), fontSize = 14.sp,
                        fontFamily = FontFamily.Serif, textAlign = TextAlign.Center))
                    Spacer(GlanceModifier.height(6.dp))
                    Text(reference, style = TextStyle(color = ColorProvider(p.accent), fontSize = 10.sp, fontWeight = FontWeight.Medium))
                }
            }
        }
    }
}

class SelahWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = SelahWidget()
}
