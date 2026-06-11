package com.example.accessibility_webview_demo

import android.app.DownloadManager
import android.content.Context
import android.net.Uri
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "receipt_downloads",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "enqueueDownload" -> {
                    val url = call.argument<String>("url")
                    val fileName = call.argument<String>("fileName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/pdf"

                    if (url.isNullOrBlank() || fileName.isNullOrBlank()) {
                        result.error("invalid_args", "url and fileName are required", null)
                        return@setMethodCallHandler
                    }

                    runCatching {
                        enqueueDownload(url, fileName, mimeType)
                    }.onSuccess { downloadId ->
                        result.success(
                            mapOf(
                                "downloadId" to downloadId,
                                "fileName" to fileName,
                            ),
                        )
                    }.onFailure { error ->
                        result.error("download_failed", error.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun enqueueDownload(
        url: String,
        fileName: String,
        mimeType: String,
    ): Long {
        val request = DownloadManager.Request(Uri.parse(url))
            .setMimeType(mimeType)
            .setTitle(fileName)
            .setDescription("Downloading receipt")
            .setNotificationVisibility(
                DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED,
            )
            .setAllowedOverMetered(true)
            .setAllowedOverRoaming(true)
            .setDestinationInExternalPublicDir(
                Environment.DIRECTORY_DOWNLOADS,
                fileName,
            )

        val downloadManager =
            getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        return downloadManager.enqueue(request)
    }
}
