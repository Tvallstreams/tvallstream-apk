package com.example.tvallstream

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        val prefs = getSharedPreferences(
            "tvallstream_boot",
            Context.MODE_PRIVATE
        )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.tvallstream/autostart"
        ).setMethodCallHandler { call, result ->

            when (call.method) {
                "getEnabled" -> {
                    result.success(
                        prefs.getBoolean("enabled", false)
                    )
                }

                "setEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled")

                    if (enabled == null) {
                        result.error(
                            "INVALID_VALUE",
                            "Invalid preference",
                            null
                        )
                    } else {
                        result.success(
                            prefs.edit()
                                .putBoolean("enabled", enabled)
                                .commit()
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}