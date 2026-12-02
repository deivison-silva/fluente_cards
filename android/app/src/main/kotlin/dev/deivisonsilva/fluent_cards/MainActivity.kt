package dev.deivisonsilva.fluent_cards

import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.deivisonsilva.fluent_cards/system",
        ).setMethodCallHandler { call, result ->
            val intent = when (call.method) {
                "openNotificationSettings" ->
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                "openBatterySettings" ->
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                else -> null
            }
            if (intent == null) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                startActivity(intent)
                result.success(null)
            } catch (e: Exception) {
                result.error("unavailable", e.message, null)
            }
        }
    }
}
