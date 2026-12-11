package com.nigraantv.mughaldairy

import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mughal_dairy/whatsapp")
            .setMethodCallHandler { call, result ->
                if (call.method != "sendImage") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                val number = call.argument<String>("number")?.filter { it.isDigit() }
                val caption = call.argument<String>("caption") ?: ""
                if (path.isNullOrBlank() || number.isNullOrBlank()) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                val file = File(path)
                if (!file.exists()) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                val uri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    file
                )
                var sent = false
                for (pkg in listOf("com.whatsapp", "com.whatsapp.w4b")) {
                    try {
                        packageManager.getPackageInfo(pkg, 0)
                    } catch (_: PackageManager.NameNotFoundException) {
                        continue
                    }
                    try {
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "image/jpeg"
                            setPackage(pkg)
                            putExtra(Intent.EXTRA_STREAM, uri)
                            putExtra(Intent.EXTRA_TEXT, caption)
                            // Seedha isi number ki chat khule, JPG attach ho.
                            putExtra("jid", "$number@s.whatsapp.net")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(intent)
                        sent = true
                        break
                    } catch (_: Exception) {
                        // Doosra WhatsApp variant try karo.
                    }
                }
                result.success(sent)
            }
    }
}
