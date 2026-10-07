package com.jlmeunier.sensors

import android.content.Context
import android.content.SharedPreferences

private const val PREFS_FILE = "sensor_widget"

private fun prefs(context: Context): SharedPreferences =
    context.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE)

/** User settings, edited from the Flutter settings screen. */
data class Settings(
    val pmSensorId: String = "",
    val tempSensorId: String = "",
    val showTimestamp: Boolean = true,
    val showTemperature: Boolean = true,
    val showPm25: Boolean = true,
    val showPm10: Boolean = true,
    val showHumidity: Boolean = false,
    val showPressure: Boolean = false,
    val showSeaLevelPressure: Boolean = false,
    val refreshMinutes: Int = 60,
    val transparent: Boolean = true,
    /** ARGB, alpha included. Only used when [transparent] is false. */
    val backgroundColor: Int = 0xCC263238.toInt(),
    /** When true, white or dark text is picked to contrast with the background. */
    val textColorAuto: Boolean = true,
    /** ARGB. Only used when [textColorAuto] is false. */
    val textColor: Int = 0xFFFFFFFF.toInt(),
    /** "system" (phone setting), "24h" or "12h". */
    val timeFormat: String = "system",
) {
    fun toMap(): Map<String, Any> = mapOf(
        "pmSensorId" to pmSensorId,
        "tempSensorId" to tempSensorId,
        "showTimestamp" to showTimestamp,
        "showTemperature" to showTemperature,
        "showPm25" to showPm25,
        "showPm10" to showPm10,
        "showHumidity" to showHumidity,
        "showPressure" to showPressure,
        "showSeaLevelPressure" to showSeaLevelPressure,
        "refreshMinutes" to refreshMinutes,
        "transparent" to transparent,
        "backgroundColor" to backgroundColor,
        "textColorAuto" to textColorAuto,
        "textColor" to textColor,
        "timeFormat" to timeFormat,
    )

    fun save(context: Context) {
        prefs(context).edit()
            .putString("pmSensorId", pmSensorId)
            .putString("tempSensorId", tempSensorId)
            .putBoolean("showTimestamp", showTimestamp)
            .putBoolean("showTemperature", showTemperature)
            .putBoolean("showPm25", showPm25)
            .putBoolean("showPm10", showPm10)
            .putBoolean("showHumidity", showHumidity)
            .putBoolean("showPressure", showPressure)
            .putBoolean("showSeaLevelPressure", showSeaLevelPressure)
            .putInt("refreshMinutes", refreshMinutes)
            .putBoolean("transparent", transparent)
            .putInt("backgroundColor", backgroundColor)
            .putBoolean("textColorAuto", textColorAuto)
            .putInt("textColor", textColor)
            .putString("timeFormat", timeFormat)
            .apply()
    }

    companion object {
        fun load(context: Context): Settings {
            val p = prefs(context)
            val d = Settings()
            return Settings(
                pmSensorId = p.getString("pmSensorId", d.pmSensorId)!!,
                tempSensorId = p.getString("tempSensorId", d.tempSensorId)!!,
                showTimestamp = p.getBoolean("showTimestamp", d.showTimestamp),
                showTemperature = p.getBoolean("showTemperature", d.showTemperature),
                showPm25 = p.getBoolean("showPm25", d.showPm25),
                showPm10 = p.getBoolean("showPm10", d.showPm10),
                showHumidity = p.getBoolean("showHumidity", d.showHumidity),
                showPressure = p.getBoolean("showPressure", d.showPressure),
                showSeaLevelPressure = p.getBoolean("showSeaLevelPressure", d.showSeaLevelPressure),
                refreshMinutes = p.getInt("refreshMinutes", d.refreshMinutes),
                transparent = p.getBoolean("transparent", d.transparent),
                backgroundColor = p.getInt("backgroundColor", d.backgroundColor),
                textColorAuto = p.getBoolean("textColorAuto", d.textColorAuto),
                textColor = p.getInt("textColor", d.textColor),
                timeFormat = p.getString("timeFormat", d.timeFormat)!!,
            )
        }

        /** Builds settings from the map sent by Flutter (numbers may arrive as Int or Long). */
        fun fromMap(map: Map<*, *>): Settings {
            val d = Settings()
            return Settings(
                pmSensorId = (map["pmSensorId"] as? String)?.trim() ?: d.pmSensorId,
                tempSensorId = (map["tempSensorId"] as? String)?.trim() ?: d.tempSensorId,
                showTimestamp = map["showTimestamp"] as? Boolean ?: d.showTimestamp,
                showTemperature = map["showTemperature"] as? Boolean ?: d.showTemperature,
                showPm25 = map["showPm25"] as? Boolean ?: d.showPm25,
                showPm10 = map["showPm10"] as? Boolean ?: d.showPm10,
                showHumidity = map["showHumidity"] as? Boolean ?: d.showHumidity,
                showPressure = map["showPressure"] as? Boolean ?: d.showPressure,
                showSeaLevelPressure = map["showSeaLevelPressure"] as? Boolean ?: d.showSeaLevelPressure,
                refreshMinutes = (map["refreshMinutes"] as? Number)?.toInt() ?: d.refreshMinutes,
                transparent = map["transparent"] as? Boolean ?: d.transparent,
                backgroundColor = (map["backgroundColor"] as? Number)?.toInt() ?: d.backgroundColor,
                textColorAuto = map["textColorAuto"] as? Boolean ?: d.textColorAuto,
                textColor = (map["textColor"] as? Number)?.toInt() ?: d.textColor,
                timeFormat = map["timeFormat"] as? String ?: d.timeFormat,
            )
        }
    }
}

/** Last readings and refresh status, written by [SensorWorker] and shown by the widget. */
data class WidgetState(
    val pm25: Double? = null,
    val pm10: Double? = null,
    val temperature: Double? = null,
    /** Relative humidity, %. */
    val humidity: Double? = null,
    /** Station and sea-level pressure, Pa (as sent by the API). */
    val pressure: Double? = null,
    val seaLevelPressure: Double? = null,
    /** Measurement times, epoch millis (0 = unknown). */
    val pmTime: Long = 0,
    val tempTime: Long = 0,
    val error: String? = null,
    /** When the current read started, epoch millis (0 = not reading). */
    val loadingSince: Long = 0,
) {
    val isLoading: Boolean
        get() = loadingSince > 0 && System.currentTimeMillis() - loadingSince < LOADING_TIMEOUT_MS

    fun save(context: Context) {
        prefs(context).edit()
            .putDouble("pm25", pm25)
            .putDouble("pm10", pm10)
            .putDouble("temperature", temperature)
            .putDouble("humidity", humidity)
            .putDouble("pressure", pressure)
            .putDouble("seaLevelPressure", seaLevelPressure)
            .putLong("pmTime", pmTime)
            .putLong("tempTime", tempTime)
            .putString("error", error)
            .putLong("loadingSince", loadingSince)
            .apply()
    }

    companion object {
        /** A read that has not finished by then is considered dead (e.g. waiting for network). */
        private const val LOADING_TIMEOUT_MS = 2 * 60 * 1000L

        fun load(context: Context): WidgetState {
            val p = prefs(context)
            return WidgetState(
                pm25 = p.getDouble("pm25"),
                pm10 = p.getDouble("pm10"),
                temperature = p.getDouble("temperature"),
                humidity = p.getDouble("humidity"),
                pressure = p.getDouble("pressure"),
                seaLevelPressure = p.getDouble("seaLevelPressure"),
                pmTime = p.getLong("pmTime", 0),
                tempTime = p.getLong("tempTime", 0),
                error = p.getString("error", null),
                loadingSince = p.getLong("loadingSince", 0),
            )
        }

        fun setLoading(context: Context) {
            load(context).copy(loadingSince = System.currentTimeMillis()).save(context)
        }

        fun clear(context: Context) = WidgetState().save(context)

        private fun SharedPreferences.Editor.putDouble(key: String, value: Double?) =
            if (value == null) remove(key) else putLong(key, value.toRawBits())

        private fun SharedPreferences.getDouble(key: String): Double? =
            if (contains(key)) Double.fromBits(getLong(key, 0)) else null
    }
}
