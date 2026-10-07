package com.jlmeunier.sensors

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.text.format.DateFormat
import android.text.format.DateUtils
import android.view.View
import android.widget.RemoteViews
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import java.util.concurrent.TimeUnit

/**
 * Home-screen widget. Tap anywhere = refresh now, tap ⚙ = open the settings screen.
 */
class SensorWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        render(context, manager, appWidgetIds)
        schedulePeriodic(context, ExistingPeriodicWorkPolicy.KEEP)
    }

    override fun onEnabled(context: Context) {
        schedulePeriodic(context, ExistingPeriodicWorkPolicy.KEEP)
    }

    override fun onDisabled(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(PERIODIC_WORK)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) refreshNow(context)
    }

    companion object {
        private const val ACTION_REFRESH = "com.jlmeunier.sensors.ACTION_REFRESH"
        private const val PERIODIC_WORK = "sensor_periodic_refresh"
        private const val ONE_SHOT_WORK = "sensor_refresh_now"
        const val EXTRA_FROM_WIDGET = "fromWidget"

        private val networkConstraint =
            Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()

        /** Shows the reading indicator immediately, then reads the sensors in the background. */
        fun refreshNow(context: Context) {
            WidgetState.setLoading(context)
            updateAll(context)
            val request = OneTimeWorkRequestBuilder<SensorWorker>()
                .setConstraints(networkConstraint)
                .build()
            WorkManager.getInstance(context)
                .enqueueUniqueWork(ONE_SHOT_WORK, ExistingWorkPolicy.KEEP, request)
        }

        /** KEEP leaves an existing schedule alone; UPDATE applies a changed refresh period. */
        fun schedulePeriodic(context: Context, policy: ExistingPeriodicWorkPolicy) {
            // 15 minutes is the minimum period allowed by WorkManager.
            val minutes = Settings.load(context).refreshMinutes.coerceAtLeast(15).toLong()
            val request = PeriodicWorkRequestBuilder<SensorWorker>(minutes, TimeUnit.MINUTES)
                .setConstraints(networkConstraint)
                .build()
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(PERIODIC_WORK, policy, request)
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SensorWidgetProvider::class.java))
            render(context, manager, ids)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val views = buildViews(context, Settings.load(context), WidgetState.load(context))
            for (id in ids) manager.updateAppWidget(id, views)
        }

        private fun buildViews(context: Context, s: Settings, st: WidgetState): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.sensor_widget)

            // Background: a rounded white shape, tinted and faded to the chosen color.
            val bg = if (s.transparent) Color.TRANSPARENT else s.backgroundColor
            views.setInt(R.id.background, "setColorFilter", bg or 0xFF000000.toInt())
            views.setInt(R.id.background, "setImageAlpha", Color.alpha(bg))

            val textColor = if (s.textColorAuto) textColorFor(bg) else s.textColor or 0xFF000000.toInt()
            val valueColor = if (st.isLoading) (textColor and 0x00FFFFFF) or 0x80000000.toInt() else textColor
            val labels = intArrayOf(
                R.id.label_pm25, R.id.label_pm10, R.id.label_temp,
                R.id.label_hum, R.id.label_pres, R.id.label_slp, R.id.time,
            )
            for (label in labels) {
                views.setTextColor(label, textColor)
            }
            if (textColor == Color.WHITE) {
                views.setImageViewResource(R.id.settings, R.drawable.ic_settings) // outlined, for any wallpaper
            } else {
                views.setImageViewResource(R.id.settings, R.drawable.ic_settings_dark)
                views.setInt(R.id.settings, "setColorFilter", textColor)
            }

            // All values are rounded to the nearest integer; "—" when the sensor does not provide it.
            fun row(rowId: Int, valueId: Int, visible: Boolean, value: Double?, unit: String) {
                views.setViewVisibility(rowId, if (visible) View.VISIBLE else View.GONE)
                views.setTextViewText(valueId, value?.let { "${Math.round(it)}$unit" } ?: "—")
                views.setTextColor(valueId, valueColor)
            }
            row(R.id.row_pm25, R.id.value_pm25, s.showPm25, st.pm25, " µg/m³")
            row(R.id.row_pm10, R.id.value_pm10, s.showPm10, st.pm10, " µg/m³")
            row(R.id.row_temp, R.id.value_temp, s.showTemperature, st.temperature, " °C")
            row(R.id.row_hum, R.id.value_hum, s.showHumidity, st.humidity, " %")
            row(R.id.row_pres, R.id.value_pres, s.showPressure, st.pressure?.div(100), " hPa")
            row(R.id.row_slp, R.id.value_slp, s.showSeaLevelPressure, st.seaLevelPressure?.div(100), " hPa")

            val footer = when {
                s.pmSensorId.isEmpty() && s.tempSensorId.isEmpty() -> context.getString(R.string.widget_not_configured)
                !s.showTimestamp -> if (st.error != null) "⚠" else ""
                else -> (if (st.error != null) "⚠ " else "") + formatTime(context, measurementTime(s, st), s.timeFormat)
            }
            views.setTextViewText(R.id.time, footer)
            views.setViewVisibility(R.id.progress, if (st.isLoading) View.VISIBLE else View.GONE)

            views.setOnClickPendingIntent(R.id.root, refreshIntent(context))
            views.setOnClickPendingIntent(R.id.settings, settingsIntent(context))
            return views
        }

        /** The time shown: the older of the displayed measurements, so the widget never looks fresher than it is. */
        private fun measurementTime(s: Settings, st: WidgetState): Long {
            val times = buildList {
                if ((s.showPm25 || s.showPm10) && st.pmTime > 0) add(st.pmTime)
                val showsTempSensor = s.showTemperature || s.showHumidity || s.showPressure || s.showSeaLevelPressure
                if (showsTempSensor && st.tempTime > 0) add(st.tempTime)
            }
            return times.minOrNull() ?: maxOf(st.pmTime, st.tempTime)
        }

        private fun formatTime(context: Context, time: Long, format: String): String {
            if (time <= 0) return "—"
            val use24h = when (format) {
                "24h" -> true
                "12h" -> false
                else -> DateFormat.is24HourFormat(context)
            }
            val clock = DateFormat.format(if (use24h) "HH:mm" else "h:mm a", time).toString()
            return if (DateUtils.isToday(time)) clock
            else DateFormat.format("d MMM", time).toString() + " " + clock
        }

        /** White text on dark or transparent backgrounds, dark text on light ones. */
        private fun textColorFor(bg: Int): Int {
            if (Color.alpha(bg) < 100) return Color.WHITE
            val luminance = (0.299 * Color.red(bg) + 0.587 * Color.green(bg) + 0.114 * Color.blue(bg)) / 255
            return if (luminance > 0.6) 0xDE000000.toInt() else Color.WHITE
        }

        private fun refreshIntent(context: Context): PendingIntent {
            val intent = Intent(context, SensorWidgetProvider::class.java).setAction(ACTION_REFRESH)
            return PendingIntent.getBroadcast(
                context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun settingsIntent(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .putExtra(EXTRA_FROM_WIDGET, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(
                context, 1, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
