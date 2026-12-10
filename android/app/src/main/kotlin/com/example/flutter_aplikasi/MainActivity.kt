package com.example.flutter_aplikasi

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.flutter_aplikasi/launcher_icon"

    private val aliasMap = mapOf(
        "default" to "com.example.flutter_aplikasi.MainActivityDefault",
        "alt1" to "com.example.flutter_aplikasi.MainActivityAlt1",
        "alt2" to "com.example.flutter_aplikasi.MainActivityAlt2"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLauncherPreset" -> {
                        result.success(getCurrentPreset())
                    }
                    "setLauncherPreset" -> {
                        val preset = call.argument<String>("preset") ?: "default"
                        val success = applyLauncherPreset(preset)
                        if (success) {
                            result.success(true)
                        } else {
                            result.error(
                                "INVALID_PRESET",
                                "Preset launcher tidak dikenal: $preset",
                                null
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getCurrentPreset(): String {
        val pm = packageManager
        for ((key, className) in aliasMap) {
            val state = pm.getComponentEnabledSetting(
                ComponentName(packageName, className)
            )
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return key
            }
        }
        return "default"
    }

    private fun applyLauncherPreset(preset: String): Boolean {
        val targetClassName = aliasMap[preset] ?: return false

        // Hindari toggle ulang jika preset sudah aktif agar launcher tidak reload terus
        if (getCurrentPreset() == preset) {
            return true
        }

        val pm = packageManager

        // 1. Aktifkan alias tujuan terlebih dahulu
        pm.setComponentEnabledSetting(
            ComponentName(packageName, targetClassName),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP
        )

        // 2. Nonaktifkan alias lainnya
        for ((key, className) in aliasMap) {
            if (key != preset) {
                pm.setComponentEnabledSetting(
                    ComponentName(packageName, className),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
        }

        return true
    }
}