package de.linefm.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Time zone or clock change: the scheduled alarms are stored as absolute
 * times in the AlarmManager, so "7:00 local time" is wrong afterwards.
 * Rescheduling is not possible without the Dart runtime and the app should
 * not start just for that. The receiver therefore only sets a marker; the app
 * reschedules everything on the next start or open (AlarmBootstrap) and
 * clears the marker.
 *
 * Limit: until then the alarms ring at the old time.
 */
class TimeChangeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_TIMEZONE_CHANGED && intent.action != Intent.ACTION_TIME_CHANGED) return
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(FLAG, true)
            .apply()
    }

    companion object {
        // shared_preferences stores its keys under "flutter.".
        const val PREFS = "FlutterSharedPreferences"
        const val FLAG = "flutter.linefm-alarm-needs-reschedule"
    }
}
