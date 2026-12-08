package com.example.data

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Two small channels used by the Dart side:
 *
 *  - EventChannel  "williams/tilt":   accelerometer [x, y, z] in m/s^2, already
 *    rotated to the screen (x = towards the right edge of the screen, y =
 *    towards the top edge), so tilt works in both landscape directions.
 *  - MethodChannel "williams/system": keepScreenOn(bool).
 *
 * No plugin needed, which keeps the old Gradle / AGP setup out of trouble.
 */
class MainActivity : FlutterActivity() {
    private var sensorManager: SensorManager? = null
    private var listener: SensorEventListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, "williams/tilt").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    startTilt(events)
                }

                override fun onCancel(arguments: Any?) {
                    stopTilt()
                }
            }
        )

        MethodChannel(messenger, "williams/system").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepScreenOn" -> {
                    val on = call.arguments as? Boolean ?: false
                    if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startTilt(events: EventChannel.EventSink) {
        stopTilt()
        val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (accel == null) {
            events.error("NO_SENSOR", "This phone has no accelerometer", null)
            return
        }
        val l = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                val x = e.values[0]
                val y = e.values[1]
                val z = e.values[2]
                @Suppress("DEPRECATION")
                val rotation = (getSystemService(Context.WINDOW_SERVICE) as WindowManager)
                    .defaultDisplay.rotation
                val sx: Float
                val sy: Float
                when (rotation) {
                    Surface.ROTATION_90 -> { sx = -y; sy = x }
                    Surface.ROTATION_180 -> { sx = -x; sy = -y }
                    Surface.ROTATION_270 -> { sx = y; sy = -x }
                    else -> { sx = x; sy = y }
                }
                events.success(listOf(sx.toDouble(), sy.toDouble(), z.toDouble()))
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        sm.registerListener(l, accel, SensorManager.SENSOR_DELAY_GAME)
        sensorManager = sm
        listener = l
    }

    private fun stopTilt() {
        val l = listener
        if (l != null) sensorManager?.unregisterListener(l)
        listener = null
    }

    override fun onDestroy() {
        stopTilt()
        super.onDestroy()
    }
}
