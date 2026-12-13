package com.pujanggapos.pujangga_pos

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "pujangga_pos/support_email"
        ).setMethodCallHandler { call, result ->
            if (call.method != "composeEmail") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val recipient = call.arguments as? String
            if (recipient.isNullOrBlank()) {
                result.error("invalid_recipient", "Email recipient is required.", null)
                return@setMethodCallHandler
            }

            val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:$recipient"))
            try {
                startActivity(intent)
                result.success(true)
            } catch (_: ActivityNotFoundException) {
                result.success(false)
            } catch (_: SecurityException) {
                result.success(false)
            }
        }
    }
}
