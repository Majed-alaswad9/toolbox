package com.ma.toolix

import android.app.Activity
import android.app.usage.StorageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.os.StatFs
import android.os.storage.StorageManager
import android.util.DisplayMetrics
import android.view.Surface
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.IOException

/**
 * Reads the device, its battery, storage, screen and sensors for the device
 * tools.
 * Nothing here needs a permission or identifies the device.
 */
internal class DeviceDetails(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val context: Context = activity.applicationContext

    // Reading the storage can take seconds, so it stays off the main thread.
    private val methods = MethodChannel(
        messenger, "com.ma.toolix/device", StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue()
    )
    private val events = EventChannel(messenger, "com.ma.toolix/device/battery")
    private val sensors = DeviceSensors(activity, messenger)
    private var watcher: BroadcastReceiver? = null

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    fun dispose() {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        sensors.dispose()
        onCancel(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "device" -> result.success(device())
                "battery" -> result.success(battery())
                "storage" -> result.success(storage())
                "screen" -> result.success(screen())
                "accelerometer", "gyroscope", "compass" -> {
                    val facts = sensors.facts(call.method)
                    if (facts == null) {
                        result.error("missing", null, null)
                    } else {
                        result.success(facts)
                    }
                }
                else -> result.notImplemented()
            }
        } catch (error: RuntimeException) {
            result.error("unavailable", error.javaClass.simpleName, null)
        }
    }

    // Battery changes. Only the system can send these broadcasts.
    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        onCancel(null)
        watcher = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = sink.success(null)
        }.also {
            context.registerReceiver(it, IntentFilter().apply {
                addAction(Intent.ACTION_BATTERY_CHANGED)
                addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
            })
        }
    }

    override fun onCancel(arguments: Any?) {
        watcher?.let(context::unregisterReceiver)
        watcher = null
    }

    private fun device() = mapOf(
        "model" to Build.MODEL,
        "code" to Build.DEVICE,
        "manufacturer" to Build.MANUFACTURER,
        "system" to "Android",
        "version" to Build.VERSION.RELEASE,
        "api" to Build.VERSION.SDK_INT,
        "patch" to Build.VERSION.SECURITY_PATCH,
        "build" to Build.DISPLAY,
    )

    private fun battery(): Map<String, Any?> {
        // The last broadcast is kept, so this answers at once.
        val now = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val manager = context.getSystemService(BatteryManager::class.java)
        val present = now?.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true) == true
        val level = now?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = now?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val state = when (now?.getIntExtra(BatteryManager.EXTRA_STATUS, -1)) {
            BatteryManager.BATTERY_STATUS_CHARGING -> "charging"
            BatteryManager.BATTERY_STATUS_FULL -> "full"
            BatteryManager.BATTERY_STATUS_DISCHARGING -> "unplugged"
            BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "idle"
            else -> null
        }
        return mapOf(
            "level" to if (present && level >= 0 && scale > 0) level * 100 / scale else null,
            "state" to if (present) state else null,
            "source" to when (now?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)) {
                BatteryManager.BATTERY_PLUGGED_AC -> "ac"
                BatteryManager.BATTERY_PLUGGED_USB -> "usb"
                BatteryManager.BATTERY_PLUGGED_WIRELESS -> "wireless"
                // BATTERY_PLUGGED_DOCK, a constant since Android 13.
                8 -> "dock"
                else -> null
            },
            "saver" to context.getSystemService(PowerManager::class.java)?.isPowerSaveMode,
            "health" to when (now?.getIntExtra(BatteryManager.EXTRA_HEALTH, 0)) {
                BatteryManager.BATTERY_HEALTH_GOOD -> "good"
                BatteryManager.BATTERY_HEALTH_OVERHEAT -> "hot"
                BatteryManager.BATTERY_HEALTH_COLD -> "cold"
                BatteryManager.BATTERY_HEALTH_DEAD -> "dead"
                BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "voltage"
                BatteryManager.BATTERY_HEALTH_UNSPECIFIED_FAILURE -> "failure"
                else -> null
            },
            // Tenths of a degree Celsius. Zero is what devices without a
            // sensor report.
            "temperature" to now?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0)
                ?.takeIf { present && it != 0 },
            "untilFull" to if (Build.VERSION.SDK_INT >= 28 && state == "charging") {
                manager?.computeChargeTimeRemaining()?.takeIf { it > 0 }
            } else {
                null
            },
        )
    }

    /** The whole storage as sold, like the system's settings show it. */
    private fun storage(): Map<String, Any> {
        if (Build.VERSION.SDK_INT >= 26) {
            try {
                val stats = context.getSystemService(StorageStatsManager::class.java)
                return mapOf(
                    "total" to stats.getTotalBytes(StorageManager.UUID_DEFAULT),
                    "available" to stats.getFreeBytes(StorageManager.UUID_DEFAULT),
                )
            } catch (_: IOException) {
                // The data partition below still answers.
            } catch (_: SecurityException) {
            }
        }
        val data = StatFs(Environment.getDataDirectory().path)
        return mapOf("total" to data.totalBytes, "available" to data.availableBytes)
    }

    @Suppress("DEPRECATION")
    private fun screen(): Map<String, Any?> {
        val display = (if (Build.VERSION.SDK_INT >= 30) activity.display else null)
            ?: activity.windowManager.defaultDisplay
        val metrics = DisplayMetrics().also(display::getRealMetrics)
        val turned = display.rotation == Surface.ROTATION_90 ||
            display.rotation == Surface.ROTATION_270
        val modes = display.supportedModes
        // The sharpest mode is the panel. Some phones draw fewer pixels.
        val panel = modes.maxByOrNull { it.physicalWidth.toLong() * it.physicalHeight }
            ?: display.mode
        return mapOf(
            "width" to panel.physicalWidth,
            "height" to panel.physicalHeight,
            "drawnWidth" to if (turned) metrics.heightPixels else metrics.widthPixels,
            "drawnHeight" to if (turned) metrics.widthPixels else metrics.heightPixels,
            "ratio" to metrics.density.toDouble(),
            "dpi" to metrics.densityDpi,
            "refresh" to maxOf(
                display.refreshRate,
                modes.maxOfOrNull { it.refreshRate } ?: 0f,
            ).toDouble(),
        )
    }
}
