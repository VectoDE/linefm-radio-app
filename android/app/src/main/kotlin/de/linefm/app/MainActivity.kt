package de.linefm.app

import android.app.UiModeManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The only activity. audio_service requires [AudioServiceActivity] (shared
 * FlutterEngine with the playback service, also for Android Auto).
 *
 * The activity passes deep links `linefm://play?station=<slug>` (home screen
 * widget, alarm) and `https://app.linefm.de/?station=<slug>` (shared links)
 * on to Dart through the channel `de.linefm.app/deep_links`:
 * - `getInitialLink` → link the app was started with (once).
 * - `onLink(String)` → link while the app is running (onNewIntent).
 * - `isTelevision` → true on Android TV (remote control navigation).
 *
 * Flutter's built-in deep linking is off ([shouldHandleDeeplinking]): the
 * app has no named routes, a link would otherwise go to the navigator as the
 * route `/?station=…` and fail there.
 */
class MainActivity : AudioServiceActivity() {
    private var channel: MethodChannel? = null
    private var alarmChannel: MethodChannel? = null
    private var initialLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null) initialLink = linkFrom(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        alarmChannel = AlarmChannel.register(flutterEngine, this)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLink" -> {
                        result.success(initialLink)
                        initialLink = null
                    }
                    "isTelevision" -> result.success(isTelevision())
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        alarmChannel?.setMethodCallHandler(null)
        alarmChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = linkFrom(intent) ?: return
        val active = channel
        if (active == null) {
            initialLink = link
        } else {
            active.invokeMethod("onLink", link)
        }
    }

    /** Android TV (Google TV, Fire TV): remote control instead of touch. */
    private fun isTelevision(): Boolean {
        val ui = getSystemService(Context.UI_MODE_SERVICE) as UiModeManager
        return ui.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
    }

    override fun shouldHandleDeeplinking(): Boolean = false

    companion object {
        const val CHANNEL = "de.linefm.app/deep_links"
        const val WEB_HOST = "app.linefm.de"

        /** Own links only; intents reopened from history are not handled again. */
        fun linkFrom(intent: Intent?): String? {
            if (intent == null || intent.action != Intent.ACTION_VIEW) return null
            if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
            val data = intent.data ?: return null
            val app = data.scheme == "linefm" && data.host == "play"
            val web = data.scheme == "https" && data.host == WEB_HOST
            if (!app && !web) return null
            return data.toString()
        }
    }
}
