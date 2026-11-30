package com.byteahmed.promptcraft

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.widget.Toast
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.nio.charset.StandardCharsets
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.byteahmed.promptcraft/native"
        private const val GEMINI_PACKAGE = "com.google.android.apps.bard"
        private const val MAX_CLIPBOARD_BYTES = 25 * 1024 * 1024
    }

    private val httpExecutor = Executors.newCachedThreadPool()

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
    }

    override fun onDestroy() {
        httpExecutor.shutdownNow()
        super.onDestroy()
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

                    "getDeviceInfo" -> {
                        val manufacturer = (Build.MANUFACTURER ?: "").trim()
                        val model = (Build.MODEL ?: "").trim()
                        val fullModel = if (model.lowercase().startsWith(manufacturer.lowercase())) {
                            model
                        } else {
                            "$manufacturer $model".trim()
                        }
                        val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                        result.success(
                            mapOf(
                                "model" to fullModel,
                                "sdkInt" to Build.VERSION.SDK_INT,
                                "abi" to abi,
                            ),
                        )
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")?.trim().orEmpty()
                        result.success(installDownloadedApk(path))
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

                    "openGeminiWithPrompt" -> {
                        val prompt = call.argument<String>("prompt")?.trim().orEmpty()
                        val toastPrefilled = call.argument<String>("toastPrefilled").orEmpty()
                        val toastFallback = call.argument<String>("toastFallback").orEmpty()
                        val outcome = openGeminiWithPrompt(prompt, toastPrefilled, toastFallback)
                        result.success(outcome)
                    }

                    "showNativeToast" -> {
                        val msg = call.argument<String>("message").orEmpty()
                        if (msg.isNotEmpty()) {
                            showToast(msg)
                        }
                        result.success(null)
                    }

                    "nativeHttpRequest" -> {
                        val method = call.argument<String>("method")?.uppercase() ?: "GET"
                        val urlStr = call.argument<String>("url")?.trim().orEmpty()
                        @Suppress("UNCHECKED_CAST")
                        val rawHeaders = call.argument<Map<String, Any?>>("headers") ?: emptyMap()
                        val headers = rawHeaders.mapValues { it.value?.toString().orEmpty() }
                        val body = call.argument<String>("body")
                        val timeoutMs = call.argument<Int>("timeoutMs") ?: 60000

                        if (urlStr.isEmpty()) {
                            result.success(mapOf("error" to "Empty URL"))
                            return@setMethodCallHandler
                        }

                        httpExecutor.execute {
                            val responseMap = performNativeHttpRequest(
                                method = method,
                                urlStr = urlStr,
                                headers = headers,
                                body = body,
                                timeoutMs = timeoutMs,
                            )
                            runOnUiThread {
                                try {
                                    result.success(responseMap)
                                } catch (_: Exception) {
                                }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun installDownloadedApk(filePath: String): String {
        if (filePath.isEmpty()) return "failed"
        val apkFile = File(filePath)
        if (!apkFile.exists() || apkFile.length() <= 0L) return "failed"

        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                val permIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(permIntent)
                return "permission_required"
            }

            val authority = "$packageName.promptgemini.updater_provider"
            val apkUri = FileProvider.getUriForFile(this, authority, apkFile)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(apkUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(installIntent)
            "started"
        } catch (_: Exception) {
            "failed"
        }
    }

    private fun canResolve(intent: Intent): Boolean {
        return try {
            val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.resolveActivity(
                    intent,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
            }
            resolved != null
        } catch (_: Exception) {
            false
        }
    }

    private fun copyToClipboard(text: String) {
        if (text.isEmpty()) return
        try {
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            clipboard?.setPrimaryClip(ClipData.newPlainText("Prompt Gemini", text))
        } catch (_: Exception) {
        }
    }

    private fun showToast(message: String) {
        if (message.isEmpty()) return
        runOnUiThread {
            Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show()
        }
    }

    private fun openGeminiWithPrompt(
        prompt: String,
        toastPrefilled: String,
        toastFallback: String,
    ): String {
        copyToClipboard(prompt)

        // 1. Direct text handoff to Google Gemini app via ACTION_SEND (prefills input directly)
        if (prompt.isNotEmpty()) {
            try {
                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    setPackage(GEMINI_PACKAGE)
                    putExtra(Intent.EXTRA_TEXT, prompt)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                if (canResolve(sendIntent)) {
                    startActivity(sendIntent)
                    showToast(toastPrefilled)
                    return "app_prefilled"
                }
            } catch (_: Exception) {
            }

            // 2. Secondary handoff via ACTION_PROCESS_TEXT targeting Gemini
            try {
                val processIntent = Intent(Intent.ACTION_PROCESS_TEXT).apply {
                    type = "text/plain"
                    setPackage(GEMINI_PACKAGE)
                    putExtra(Intent.EXTRA_PROCESS_TEXT, prompt)
                    putExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, true)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                if (canResolve(processIntent)) {
                    startActivity(processIntent)
                    showToast(toastPrefilled)
                    return "app_prefilled"
                }
            } catch (_: Exception) {
            }
        }

        // 3. Direct app launch fallback (prompt already copied to clipboard)
        try {
            val launchIntent = packageManager.getLaunchIntentForPackage(GEMINI_PACKAGE)
            if (launchIntent != null) {
                if (prompt.isNotEmpty()) {
                    launchIntent.putExtra(Intent.EXTRA_TEXT, prompt)
                }
                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(launchIntent)
                showToast(toastFallback)
                return "app_clipboard"
            }
        } catch (_: Exception) {
        }

        // 4. Gemini app not installed -> let Flutter open Gemini web cleanly
        return "web"
    }

    private fun performNativeHttpRequest(
        method: String,
        urlStr: String,
        headers: Map<String, String>,
        body: String?,
        timeoutMs: Int,
    ): Map<String, Any> {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL(urlStr)
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = minOf(timeoutMs, 25000)
                readTimeout = timeoutMs
                useCaches = false
                instanceFollowRedirects = true
                setRequestProperty("Accept", "application/json")
                setRequestProperty("Connection", "close")
                for ((k, v) in headers) {
                    if (k.isNotEmpty() && v.isNotEmpty()) {
                        setRequestProperty(k, v)
                    }
                }
            }

            if (body != null && method != "GET" && method != "HEAD") {
                conn.doOutput = true
                if (!headers.keys.any { it.equals("Content-Type", ignoreCase = true) }) {
                    conn.setRequestProperty("Content-Type", "application/json; charset=utf-8")
                }
                val bytes = body.toByteArray(StandardCharsets.UTF_8)
                conn.setFixedLengthStreamingMode(bytes.size)
                conn.outputStream.use { out ->
                    out.write(bytes)
                    out.flush()
                }
            }

            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val text = if (stream != null) {
                BufferedReader(InputStreamReader(stream, StandardCharsets.UTF_8)).use { reader ->
                    reader.readText()
                }
            } else {
                ""
            }

            mapOf(
                "statusCode" to code,
                "body" to text,
            )
        } catch (e: Exception) {
            mapOf(
                "error" to "${e.javaClass.simpleName}: ${e.message ?: "Network error"}",
            )
        } finally {
            conn?.disconnect()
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
