package com.logbook.app.logbook_android

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.logbook.app/platform"
    private val requestCreateDoc = 4101
    private val requestOpenDoc = 4102

    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var pendingOpenResult: MethodChannel.Result? = null

    private fun dataFile(): File = File(filesDir, "logbook_data.json")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "loadData" -> {
                        try {
                            val file = dataFile()
                            if (file.exists()) {
                                result.success(file.readText(Charsets.UTF_8))
                            } else {
                                result.success(null)
                            }
                        } catch (e: Exception) {
                            result.error("LOAD_ERROR", e.message, null)
                        }
                    }

                    "saveData" -> {
                        try {
                            val content = call.argument<String>("content") ?: ""
                            val tmp = File(filesDir, "logbook_data.json.tmp")
                            tmp.writeText(content, Charsets.UTF_8)
                            val target = dataFile()
                            if (!tmp.renameTo(target)) {
                                target.writeText(content, Charsets.UTF_8)
                                tmp.delete()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SAVE_ERROR", e.message, null)
                        }
                    }

                    "shareText" -> {
                        try {
                            val text = call.argument<String>("text") ?: ""
                            val subject = call.argument<String>("subject") ?: "Logbook Export"
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(intent, subject))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_ERROR", e.message, null)
                        }
                    }

                    "saveFile" -> {
                        if (pendingSaveResult != null) {
                            result.error("BUSY", "Another save dialog is open", null)
                            return@setMethodCallHandler
                        }
                        val filename = call.argument<String>("filename") ?: "logbook-export.txt"
                        val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                        val content = call.argument<String>("content") ?: ""
                        pendingSaveResult = result
                        pendingSaveContent = content
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = mimeType
                            putExtra(Intent.EXTRA_TITLE, filename)
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, requestCreateDoc)
                        } catch (e: Exception) {
                            pendingSaveResult = null
                            pendingSaveContent = null
                            result.error("SAVE_FILE_ERROR", e.message, null)
                        }
                    }

                    "openFile" -> {
                        if (pendingOpenResult != null) {
                            result.error("BUSY", "Another file picker is open", null)
                            return@setMethodCallHandler
                        }
                        pendingOpenResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/plain", "application/octet-stream")
                            )
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, requestOpenDoc)
                        } catch (e: Exception) {
                            pendingOpenResult = null
                            result.error("OPEN_FILE_ERROR", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Using FlutterActivity result forwarding")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)

        when (requestCode) {
            requestCreateDoc -> {
                val res = pendingSaveResult
                val content = pendingSaveContent
                pendingSaveResult = null
                pendingSaveContent = null
                if (res == null) return
                val uri: Uri? = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null && content != null) {
                    try {
                        contentResolver.openOutputStream(uri)?.use { stream ->
                            stream.write(content.toByteArray(Charsets.UTF_8))
                            stream.flush()
                        }
                        res.success(true)
                    } catch (e: Exception) {
                        res.error("WRITE_ERROR", e.message, null)
                    }
                } else {
                    res.success(false)
                }
            }

            requestOpenDoc -> {
                val res = pendingOpenResult
                pendingOpenResult = null
                if (res == null) return
                val uri: Uri? = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null) {
                    try {
                        val content = contentResolver.openInputStream(uri)?.use { stream ->
                            stream.bufferedReader(Charsets.UTF_8).readText()
                        }
                        res.success(content)
                    } catch (e: Exception) {
                        res.error("READ_ERROR", e.message, null)
                    }
                } else {
                    res.success(null)
                }
            }
        }
    }
}
