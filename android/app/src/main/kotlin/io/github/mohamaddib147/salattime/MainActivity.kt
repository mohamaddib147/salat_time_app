package io.github.mohamaddib147.salattime

import android.app.AlarmManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "salat_time/qibla_heading")
            .setStreamHandler(QiblaHeading(this))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "salat_time/dhikr_haptics")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pulse" -> {
                        vibrateDhikr(call.arguments == true)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "salat_time/adhan_settings")
            .setMethodCallHandler { call, result ->
                val app = Uri.fromParts("package", packageName, null)
                when (call.method) {
                    "batteryExempt" -> result.success(
                        getSystemService(PowerManager::class.java)
                            .isIgnoringBatteryOptimizations(packageName)
                    )
                    "country" -> {
                        // Where the phone is (network), else where the SIM is from.
                        val phone = getSystemService(TelephonyManager::class.java)
                        result.success(
                            phone?.networkCountryIso?.ifEmpty { phone.simCountryIso }
                        )
                    }
                    "notifications" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app)
                        }
                        startActivity(intent)
                        result.success(null)
                    }
                    "battery" -> {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app))
                        result.success(null)
                    }
                    "exactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                            !getSystemService(AlarmManager::class.java).canScheduleExactAlarms()) {
                            startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, app))
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun vibrateDhikr(completed: Boolean) {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            getSystemService(Vibrator::class.java)
        }
        val duration = if (completed) 65L else 24L
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val amplitude = if (completed) VibrationEffect.DEFAULT_AMPLITUDE else 120
            vibrator.vibrate(VibrationEffect.createOneShot(duration, amplitude))
        } else {
            vibrator.vibrate(duration)
        }
    }
}
