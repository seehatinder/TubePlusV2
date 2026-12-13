package com.example.tube_plus_v2

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.TrafficStats
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.DocumentsContract
import androidx.core.app.NotificationCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tubepulse/traffic_stats"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getUidTraffic") {
                val uid = Process.myUid()
                val rx = TrafficStats.getUidRxBytes(uid)
                val tx = TrafficStats.getUidTxBytes(uid)
                if (rx == TrafficStats.UNSUPPORTED.toLong() || tx == TrafficStats.UNSUPPORTED.toLong()) {
                    result.success(null)
                } else {
                    result.success(mapOf("rxBytes" to rx, "txBytes" to tx))
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tubepulse/notifications"
        ).setMethodCallHandler { call, result ->
            if (call.method == "showOfflineSaved") {
                val title = call.argument<String>("title") ?: "Saved Offline"
                val body = call.argument<String>("body") ?: "Audio is ready for offline play."
                showOfflineSavedNotification(title, body)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tubepulse/folder_picker"
        ).setMethodCallHandler { call, result ->
            if (call.method == "listAudioFiles") {
                val rawUri = call.argument<String>("treeUri")
                if (rawUri.isNullOrEmpty()) {
                    result.success(emptyList<Map<String, Any>>())
                    return@setMethodCallHandler
                }
                try {
                    val treeUri = Uri.parse(rawUri)
                    try {
                        contentResolver.takePersistableUriPermission(
                            treeUri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                    } catch (_: SecurityException) {
                        // Ignore if provider does not support persistable permissions.
                    }
                    result.success(listAudioFilesInTree(treeUri))
                } catch (e: Exception) {
                    result.error("FOLDER_READ_ERROR", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun listAudioFilesInTree(treeUri: Uri): List<Map<String, Any>> {
        val supportedExts = setOf("mp3", "m4a", "wav", "ogg", "aac", "flac", "opus")
        val results = mutableListOf<Map<String, Any>>()
        val queue = ArrayDeque<String>()
        queue.add(DocumentsContract.getTreeDocumentId(treeUri))

        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE
        )

        while (queue.isNotEmpty()) {
            val parentDocId = queue.removeFirst()
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
            contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                val nameCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                val mimeCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)
                val sizeCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_SIZE)

                while (cursor.moveToNext()) {
                    val docId = cursor.getString(idCol) ?: continue
                    val name = cursor.getString(nameCol) ?: continue
                    if (name.startsWith(".")) continue
                    val mime = cursor.getString(mimeCol) ?: ""
                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        queue.add(docId)
                        continue
                    }
                    val ext = name.substringAfterLast('.', "").lowercase()
                    if (ext !in supportedExts && !mime.startsWith("audio/")) continue

                    val size = if (!cursor.isNull(sizeCol)) cursor.getLong(sizeCol) else 0L
                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    results.add(
                        mapOf(
                            "uri" to docUri.toString(),
                            "name" to name,
                            "sizeBytes" to size
                        )
                    )
                }
            }
        }

        results.sortBy { (it["name"] as String).lowercase() }
        return results
    }

    private fun showOfflineSavedNotification(title: String, body: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "tubepulse_offline_downloads"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Offline Downloads",
                NotificationManager.IMPORTANCE_DEFAULT
            )
            manager.createNotificationChannel(channel)
        }

        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .build()

        manager.notify((System.currentTimeMillis() and 0x7FFFFFFF).toInt(), notification)
    }
}
