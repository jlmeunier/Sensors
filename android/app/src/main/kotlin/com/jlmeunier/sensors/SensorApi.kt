package com.jlmeunier.sensors

import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

/**
 * Client for the sensor.community data API.
 * `/airrohr/v1/sensor/{id}/` returns the measurements of the last 5 minutes.
 */
object SensorApi {
    /** One measurement: epoch millis and values by type (P1 = PM10, P2 = PM2.5, temperature, humidity...). */
    class Reading(val timestamp: Long, val values: Map<String, Double>)

    /** Returns the most recent measurement, or null if the sensor sent nothing in the last 5 minutes. */
    @Throws(IOException::class)
    fun latest(sensorId: String): Reading? {
        val conn = URL("https://data.sensor.community/airrohr/v1/sensor/$sensorId/")
            .openConnection() as HttpURLConnection
        conn.connectTimeout = 15_000
        conn.readTimeout = 20_000
        conn.setRequestProperty("User-Agent", "SensorsWidget/1.0 (Android)")
        try {
            if (conn.responseCode != HttpURLConnection.HTTP_OK) {
                throw IOException("HTTP ${conn.responseCode}")
            }
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            return parseLatest(JSONArray(body))
        } finally {
            conn.disconnect()
        }
    }

    private fun parseLatest(measurements: JSONArray): Reading? {
        var newest: JSONObject? = null
        for (i in 0 until measurements.length()) {
            val m = measurements.getJSONObject(i)
            // "yyyy-MM-dd HH:mm:ss" sorts correctly as a string.
            if (newest == null || m.getString("timestamp") > newest.getString("timestamp")) newest = m
        }
        newest ?: return null

        val values = mutableMapOf<String, Double>()
        val data = newest.getJSONArray("sensordatavalues")
        for (i in 0 until data.length()) {
            val d = data.getJSONObject(i)
            d.optString("value").toDoubleOrNull()?.let { values[d.getString("value_type")] = it }
        }
        val utc = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        val time = utc.parse(newest.getString("timestamp"))?.time ?: 0L
        return Reading(time, values)
    }
}
