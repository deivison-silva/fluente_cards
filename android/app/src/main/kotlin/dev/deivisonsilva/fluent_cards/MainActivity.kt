package dev.deivisonsilva.fluent_cards

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var backup: BackupChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        backup = BackupChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.deivisonsilva.fluent_cards/system",
        ).setMethodCallHandler { call, result ->
            // Answered here, not by opening a screen.
            if (call.method == "appVersion") {
                result.success(
                    packageManager.getPackageInfo(packageName, 0).versionName,
                )
                return@setMethodCallHandler
            }
            // Each entry is tried in order; the first one the phone can
            // open wins.
            val intents: List<Intent> = when (call.method) {
                // The privacy policy, in the browser.
                "openUrl" -> listOf(
                    Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url")!!)),
                )
                // Contact: the user's e-mail app, with the address filled in.
                "sendEmail" -> listOf(
                    Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
                        .putExtra(Intent.EXTRA_EMAIL, arrayOf(call.argument<String>("to")!!))
                        .putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject")),
                )
                "openNotificationSettings" -> listOf(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                )
                // This app's own page: permissions (microphone) live there.
                "openAppSettings" -> listOf(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null),
                    ),
                )
                "openBatterySettings" -> listOf(
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
                )
                // Voice data download screen of the speech engine (Google,
                // Samsung...): pinned to the default engine when known.
                "installVoiceData" -> {
                    val engine = call.argument<String>("engine")
                    listOfNotNull(
                        engine?.let {
                            Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA)
                                .setPackage(it)
                        },
                        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
                    )
                }
                "openTtsSettings" -> listOf(
                    Intent("com.android.settings.TTS_SETTINGS"),
                    Intent(Settings.ACTION_SETTINGS),
                )
                // No engine at all: Google's free, offline-capable one.
                "openTtsStore" -> listOf(
                    Intent(
                        Intent.ACTION_VIEW,
                        Uri.parse("market://details?id=$GOOGLE_TTS"),
                    ),
                    Intent(
                        Intent.ACTION_VIEW,
                        Uri.parse("https://play.google.com/store/apps/details?id=$GOOGLE_TTS"),
                    ),
                )
                else -> emptyList()
            }
            if (intents.isEmpty()) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            var lastError: Exception? = null
            for (intent in intents) {
                try {
                    startActivity(intent)
                    result.success(null)
                    return@setMethodCallHandler
                } catch (e: ActivityNotFoundException) {
                    lastError = e
                } catch (e: SecurityException) {
                    lastError = e
                }
            }
            result.error("unavailable", lastError?.message, null)
        }
    }

    @Deprecated("Activity result API; FlutterActivity is not a ComponentActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (backup?.onActivityResult(requestCode, resultCode, data) != true) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    private companion object {
        const val GOOGLE_TTS = "com.google.android.tts"
    }
}
