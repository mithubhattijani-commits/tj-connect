package com.tjconnect.app

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Host activity wiring the 'tj_connect/app_hide' MethodChannel used by
 * AppHideService on the Dart side.
 *
 * Methods:
 *   isHidden    -> AppHideHelper.isHidden
 *   hide        -> AppHideHelper.hide
 *   unhide      -> AppHideHelper.unhide
 *   hasPassword -> true when SharedPreferences holds the 'app_hide_hash'
 *                  (stored by shared_preferences under the "flutter." prefix)
 */
class MainActivity : FlutterActivity() {
    private val channelName = "tj_connect/app_hide"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "isHidden" -> result.success(
                            AppHideHelper.isHidden(packageManager, this)
                        )
                        "hide" -> {
                            AppHideHelper.hide(this)
                            result.success(null)
                        }
                        "unhide" -> {
                            AppHideHelper.unhide(this)
                            result.success(null)
                        }
                        "hasPassword" -> {
                            val prefs = getSharedPreferences(
                                "FlutterSharedPreferences",
                                Context.MODE_PRIVATE
                            )
                            result.success(prefs.contains("flutter.app_hide_hash"))
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("APP_HIDE", e.message, null)
                }
            }
    }
}
