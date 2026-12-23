package com.ma.toolix

import android.app.Activity
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import kotlin.math.sqrt

/**
 * Streams the motion sensors and the compass while a page listens. The rate
 * stays far below the one that needs a permission.
 */
internal class DeviceSensors(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val manager =
        activity.applicationContext.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val accelerometer = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val gyroscope = manager.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
    private val magnetometer = manager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)

    // Phones without a gyroscope may offer only the second one.
    private val rotation = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        ?: manager.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)

    private val streams = listOf(
        Stream(messenger, "accelerometer", listOfNotNull(accelerometer)) { event, sink ->
            sink.success(event.values.take(3).map(Float::toDouble).toDoubleArray())
        },
        Stream(messenger, "gyroscope", listOfNotNull(gyroscope)) { event, sink ->
            sink.success(event.values.take(3).map(Float::toDouble).toDoubleArray())
        },
        Stream(messenger, "compass", listOfNotNull(magnetometer, rotation), ::heading),
    )

    // From the magnetometer, sent along with each rotation.
    private var accuracy: Int? = null
    private var field: Double? = null

    /** What the system says about a sensor, or null without one. */
    fun facts(name: String): Map<String, Any?>? {
        val sensor = when (name) {
            "accelerometer" -> accelerometer
            "gyroscope" -> gyroscope
            else -> magnetometer.takeIf { rotation != null }
        } ?: return null
        return mapOf(
            "name" to sensor.name,
            "maker" to sensor.vendor,
            "range" to sensor.maximumRange.toDouble(),
        )
    }

    fun dispose() = streams.forEach(Stream::dispose)

    private fun heading(event: SensorEvent, sink: EventChannel.EventSink) {
        if (event.sensor.type == Sensor.TYPE_MAGNETIC_FIELD) {
            val (x, y, z) = event.values
            accuracy = event.accuracy
            field = sqrt((x * x + y * y + z * z).toDouble())
            return
        }
        val quaternion = FloatArray(4)
        SensorManager.getQuaternionFromVector(quaternion, event.values)
        sink.success(
            mapOf(
                "w" to quaternion[0].toDouble(),
                "x" to quaternion[1].toDouble(),
                "y" to quaternion[2].toDouble(),
                "z" to quaternion[3].toDouble(),
                // Quarter turns of the screen from the way the phone is made.
                "turn" to screenTurn(),
                "accuracy" to accuracy,
                "field" to field,
            )
        )
    }

    @Suppress("DEPRECATION")
    private fun screenTurn() = ((if (Build.VERSION.SDK_INT >= 30) activity.display else null)
        ?: activity.windowManager.defaultDisplay).rotation

    /** Listens to its sensors only while Dart listens to it. */
    private inner class Stream(
        messenger: BinaryMessenger,
        name: String,
        private val sensors: List<Sensor>,
        private val send: (SensorEvent, EventChannel.EventSink) -> Unit,
    ) : EventChannel.StreamHandler, SensorEventListener {
        private val channel = EventChannel(messenger, "com.ma.toolix/device/$name")
            .also { it.setStreamHandler(this) }
        private var sink: EventChannel.EventSink? = null
        private val sent = mutableMapOf<Int, Long>()

        fun dispose() {
            channel.setStreamHandler(null)
            onCancel(null)
        }

        override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
            onCancel(null)
            sink = events
            sensors.forEach { manager.registerListener(this, it, PERIOD_US) }
        }

        override fun onCancel(arguments: Any?) {
            manager.unregisterListener(this)
            sink = null
            sent.clear()
        }

        override fun onSensorChanged(event: SensorEvent) {
            val events = sink ?: return
            // The period is a hint: another app can make a sensor faster.
            val last = sent[event.sensor.type]
            if (last != null && event.timestamp - last < SHORTEST_NS) return
            sent[event.sensor.type] = event.timestamp
            send(event, events)
        }

        override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
    }

    private companion object {
        const val PERIOD_US = 66_000
        const val SHORTEST_NS = 50_000_000L
    }
}
