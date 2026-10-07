package com.jlmeunier.sensors

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import androidx.work.ExistingPeriodicWorkPolicy
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter settings screen. Also declared as the widget's configuration activity,
 * so it opens when the widget is placed and from the launcher's "reconfigure" action.
 */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        acceptWidgetConfiguration(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        acceptWidgetConfiguration(intent)
        // The activity was already running (e.g. reopened from the widget's ⚙): let Flutter re-read.
        channel?.invokeMethod("reload", null)
    }

    /**
     * When launched to configure a new widget, accept it right away: the widget is placed
     * even if the user leaves without saving (it then shows "tap ⚙ to configure").
     */
    private fun acceptWidgetConfiguration(intent: Intent) {
        val widgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID
        )
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        // With a configuration activity, Android does not send the first update itself.
        SensorWidgetProvider.updateAll(this)
        SensorWidgetProvider.schedulePeriodic(this, ExistingPeriodicWorkPolicy.KEEP)
    }

    private fun openedFromWidget(): Boolean =
        intent.hasExtra(AppWidgetManager.EXTRA_APPWIDGET_ID) ||
            intent.getBooleanExtra(SensorWidgetProvider.EXTRA_FROM_WIDGET, false)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sensors/settings")
        channel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "load" -> result.success(Settings.load(this).toMap())
                "openedFromWidget" -> result.success(openedFromWidget())
                "save" -> {
                    val old = Settings.load(this)
                    val new = Settings.fromMap(call.arguments as Map<*, *>)
                    new.save(this)
                    if (old.pmSensorId != new.pmSensorId || old.tempSensorId != new.tempSensorId) {
                        WidgetState.clear(this) // don't show the previous sensor's values
                    }
                    SensorWidgetProvider.schedulePeriodic(this, ExistingPeriodicWorkPolicy.UPDATE)
                    SensorWidgetProvider.refreshNow(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
