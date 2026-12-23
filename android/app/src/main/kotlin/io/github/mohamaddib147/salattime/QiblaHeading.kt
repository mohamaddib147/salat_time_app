package io.github.mohamaddib147.salattime

import android.app.Activity
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sqrt

/** Emits true heading and checks it against the local magnetic field. */
internal class QiblaHeading(private val activity: Activity) :
    EventChannel.StreamHandler, SensorEventListener {
    private val sensors = activity.getSystemService(SensorManager::class.java)
    private val rotation = FloatArray(9)
    private val fusedRotation = FloatArray(9)
    private val displayRotation = FloatArray(9)
    private val orientation = FloatArray(3)
    private var gravity: FloatArray? = null
    private var magnetic: FloatArray? = null
    private var gravityTimestamp = 0L
    private var magneticTimestamp = 0L
    private var fusedTimestamp = 0L
    private var fusedError: Double? = null
    private var sink: EventChannel.EventSink? = null
    private var declination = 0f
    private var expectedField = 0f
    private var magneticAccuracy = SensorManager.SENSOR_STATUS_UNRELIABLE
    private var lastReading = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val coordinates = arguments as? Map<*, *>
        val latitude = coordinates?.get("latitude") as? Number
        val longitude = coordinates?.get("longitude") as? Number
        if (latitude == null || longitude == null) {
            events.error("location", "Missing coordinates for true north correction", null)
            return
        }
        val magnetometer = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        if (magnetometer == null) {
            events.success(mapOf("status" to "noSensor"))
            return
        }

        val field = GeomagneticField(
            latitude.toFloat(), longitude.toFloat(), 0f, System.currentTimeMillis()
        )
        declination = field.declination
        expectedField = field.fieldStrength / 1000f
        sink = events
        val accelerometer = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (accelerometer == null ||
            !sensors.registerListener(this, accelerometer, 100_000) ||
            !sensors.registerListener(this, magnetometer, 100_000)) {
            onCancel(null)
            events.success(mapOf("status" to "unavailable"))
            return
        }
        sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)?.let {
            sensors.registerListener(this, it, 100_000)
        }
    }

    override fun onCancel(arguments: Any?) {
        sensors.unregisterListener(this)
        sink = null
        gravity = null
        magnetic = null
        gravityTimestamp = 0L
        magneticTimestamp = 0L
        fusedTimestamp = 0L
        fusedError = null
        magneticAccuracy = SensorManager.SENSOR_STATUS_UNRELIABLE
        lastReading = 0L
    }

    override fun onAccuracyChanged(sensor: Sensor, value: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) magneticAccuracy = value
    }

    override fun onSensorChanged(event: SensorEvent) {
        val events = sink ?: return
        when (event.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                SensorManager.getRotationMatrixFromVector(fusedRotation, event.values)
                fusedTimestamp = event.timestamp
                fusedError = event.values.getOrNull(4)
                    ?.takeIf { it.isFinite() && it >= 0 }
                    ?.let { it * 180.0 / PI }
                return
            }
            Sensor.TYPE_ACCELEROMETER -> {
                gravity = event.values.copyOf()
                gravityTimestamp = event.timestamp
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                magnetic = event.values.copyOf()
                magneticTimestamp = event.timestamp
                magneticAccuracy = event.accuracy
            }
            else -> return
        }
        if (event.timestamp - lastReading < 90_000_000L) return
        val g = gravity ?: return
        val m = magnetic ?: return
        if (abs(gravityTimestamp - magneticTimestamp) > 500_000_000L) return
        if (!SensorManager.getRotationMatrix(rotation, null, g, m)) return
        val trueHeading = heading(rotation) ?: return
        lastReading = event.timestamp
        val fusedHeading = if (fusedTimestamp > 0L &&
            abs(event.timestamp - fusedTimestamp) <= 250_000_000L) heading(fusedRotation) else null
        val difference = fusedHeading?.let { abs((trueHeading - it + 540.0) % 360 - 180) }
        val fieldStrength = sqrt(m[0] * m[0] + m[1] * m[1] + m[2] * m[2])
        val pauseReason = when {
            !fieldStrength.isFinite() || abs(fieldStrength - expectedField) > expectedField * 0.3f -> "field"
            magneticAccuracy < SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM -> "magnetometer"
            difference != null && difference > 12.0 -> "disagreement"
            difference != null && (fusedError ?: 0.0) > 15.0 -> "uncertainty"
            else -> null
        }
        events.success(mapOf(
            "status" to "reading",
            "heading" to trueHeading,
            "flat" to (rotation[8] >= 0.866f),
            "reliable" to (pauseReason == null),
            "pauseReason" to pauseReason
        ))
    }

    private fun heading(matrix: FloatArray): Double? {
        val (x, y) = screenAxes()
        if (!SensorManager.remapCoordinateSystem(matrix, x, y, displayRotation)) return null
        SensorManager.getOrientation(displayRotation, orientation)
        return ((orientation[0] * 180.0 / PI + declination + 360.0) % 360.0)
            .takeIf { it.isFinite() }
    }

    @Suppress("DEPRECATION")
    private fun screenAxes(): Pair<Int, Int> = when (activity.windowManager.defaultDisplay.rotation) {
        Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
        Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
        Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
        else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
    }
}
