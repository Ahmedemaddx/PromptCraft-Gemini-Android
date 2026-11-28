package com.byteahmed.promptcraft

import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.byteahmed.promptcraft/native"
        private const val GEMINI_PACKAGE = "com.google.android.apps.bard"
        private const val MAX_CLIPBOARD_BYTES = 25 * 1024 * 1024
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getClipboardImage" -> {
                        try {
                            val payload = readClipboardImage()
                            result.success(payload)
                        } catch (e: Exception) {
                            result.error("CLIPBOARD_ERROR", e.message, null)
                        }
                    }

                    "launchGeminiApp" -> {
                        try {
                            val launchIntent =
                                packageManager.getLaunchIntentForPackage(GEMINI_PACKAGE)
                            if (launchIntent != null) {
                                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(launchIntent)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun readClipboardImage(): Map<String, Any>? {
        val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: return null
        val clip = clipboard.primaryClip ?: return null
        if (clip.itemCount == 0) return null

        for (i in 0 until clip.itemCount) {
            val uri = clip.getItemAt(i).uri ?: continue
            val mime = contentResolver.getType(uri) ?: "image/png"
            if (!mime.startsWith("image/")) continue

            contentResolver.openInputStream(uri)?.use { stream ->
                val bytes = stream.readBytes()
                if (bytes.isNotEmpty() && bytes.size <= MAX_CLIPBOARD_BYTES) {
                    return mapOf(
                        "bytes" to bytes,
                        "mime" to mime,
                    )
                }
            }
        }
        return null
    }
}
