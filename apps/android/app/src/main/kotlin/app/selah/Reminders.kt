package app.selah

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.glance.appwidget.updateAll
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * Morning verse via OS-scheduled local alarms. One alarm is armed for the next occurrence;
 * firing it posts the notification and arms the following day, so no push backend is involved.
 */
object Reminders {
    private const val CHANNEL = "morning_verse"
    private const val REQUEST = 4101

    fun nextTrigger(minutesOfDay: Int, now: ZonedDateTime = ZonedDateTime.now()): ZonedDateTime {
        val today = now.toLocalDate().atTime(minutesOfDay / 60, minutesOfDay % 60).atZone(now.zone)
        return if (today.isAfter(now)) today else now.toLocalDate().plusDays(1).atTime(minutesOfDay / 60, minutesOfDay % 60).atZone(now.zone)
    }

    private fun intent(context: Context) = PendingIntent.getBroadcast(
        context, REQUEST, Intent(context, ReminderReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun sync(context: Context) {
        val prefs = context.getSharedPreferences("selah", Context.MODE_PRIVATE)
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (!prefs.getBoolean("notifOn", false)) { alarms.cancel(intent(context)); return }
        val at = nextTrigger(prefs.getInt("notifMinutes", 8 * 60))
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at.toInstant().toEpochMilli(), intent(context))
    }

    fun post(context: Context, state: AppState) {
        val nm = context.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Morning verse", NotificationManager.IMPORTANCE_DEFAULT))
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val n = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_selah)
            .setContentTitle("Morning Verse")
            .setContentText("— ${state.verse.reference}")
            .setSubText("Tap to open today’s reflection")
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        runCatching { nm.notify(LocalDate.now().toEpochDay().toInt(), n) } // denied permission is silently ignored
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            runCatching {
                val state = AppState(context.applicationContext)
                Reminders.post(context, state)
                SelahWidget().updateAll(context)
            }
            Reminders.sync(context)
            pending.finish()
        }
    }
}

/** Alarms are cleared on reboot and drift on clock or timezone changes, so re-arm them. */
class RescheduleReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Reminders.sync(context)
        CoroutineScope(Dispatchers.Default).launch { runCatching { SelahWidget().updateAll(context) } }
    }
}
