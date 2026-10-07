package com.jlmeunier.sensors

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters

/** Reads both sensors, stores the results and redraws the widgets. Used for periodic and on-tap refresh. */
class SensorWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        val context = applicationContext
        val settings = Settings.load(context)

        WidgetState.setLoading(context)
        SensorWidgetProvider.updateAll(context)

        var state = WidgetState.load(context)
        val errors = mutableListOf<String>()

        if (settings.pmSensorId.isNotEmpty()) {
            try {
                val r = SensorApi.latest(settings.pmSensorId)
                if (r == null) errors += "PM sensor: no recent data"
                else state = state.copy(pm25 = r.values["P2"], pm10 = r.values["P1"], pmTime = r.timestamp)
            } catch (e: Exception) {
                errors += "PM sensor: ${e.message ?: e.javaClass.simpleName}"
            }
        }
        if (settings.tempSensorId.isNotEmpty()) {
            try {
                val r = SensorApi.latest(settings.tempSensorId)
                if (r == null) errors += "Temperature sensor: no recent data"
                else state = state.copy(
                    temperature = r.values["temperature"],
                    humidity = r.values["humidity"],
                    pressure = r.values["pressure"],
                    seaLevelPressure = r.values["pressure_at_sealevel"],
                    tempTime = r.timestamp,
                )
            } catch (e: Exception) {
                errors += "Temperature sensor: ${e.message ?: e.javaClass.simpleName}"
            }
        }

        state.copy(error = errors.joinToString("\n").ifEmpty { null }, loadingSince = 0).save(context)
        SensorWidgetProvider.updateAll(context)
        // Always succeed: a failed read is shown on the widget, and the next period will retry.
        return Result.success()
    }
}
