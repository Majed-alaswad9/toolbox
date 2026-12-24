package com.ma.toolix

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/** Reads a single user-shared content URI. Nothing is written to disk. */
class JsonInbox(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.ma.toolix/json_inbox")
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pending: Map<String, Any>? = null
    private var disposed = false

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "take") {
                val value = pending
                pending = null
                result.success(value)
            } else {
                result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    fun receive(intent: Intent?) {
        intent ?: return
        val uri = try {
            when (intent.action) {
                Intent.ACTION_VIEW -> intent.data
                Intent.ACTION_SEND -> intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                    ?: intent.clipData?.takeIf { it.itemCount == 1 }?.getItemAt(0)?.uri
                else -> return
            }
        } catch (_: Exception) {
            publish(mapOf("error" to "unsupported"))
            return
        }
        val mime = intent.type
        if (uri?.scheme != "content") {
            publish(mapOf("error" to "unsupported"))
            return
        }
        executor.execute {
            val result = try {
                read(uri, mime)
            } catch (_: Exception) {
                mapOf("error" to "unreadable")
            }
            main.post { publish(result) }
        }
    }

    private fun read(uri: Uri, mime: String?): Map<String, Any> {
        val resolver = context.contentResolver
        val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
        val isJson = mime == "application/json" || mime == "text/json" ||
            resolver.getType(uri) in listOf("application/json", "text/json") ||
            name?.endsWith(".json", ignoreCase = true) == true
        if (!isJson) return mapOf("error" to "unsupported")
        val label = name ?: "JSON"
        val bytes = ByteArrayOutputStream()
        val stream = resolver.openInputStream(uri) ?: return mapOf("error" to "unreadable")
        stream.use {
            val buffer = ByteArray(8192)
            while (true) {
                val count = it.read(buffer)
                if (count < 0) break
                if (count > LIMIT - bytes.size()) return mapOf("name" to label, "error" to "tooLarge")
                bytes.write(buffer, 0, count)
            }
        }
        return mapOf("name" to label, "bytes" to bytes.toByteArray())
    }

    private fun publish(result: Map<String, Any>) {
        if (disposed) return
        pending = result
        // Dart pulls this after starting even if it missed the notification.
        channel.invokeMethod("available", null)
    }

    fun dispose() {
        disposed = true
        pending = null
        executor.shutdownNow()
        channel.setMethodCallHandler(null)
    }

    companion object {
        private const val LIMIT = 1024 * 1024
    }
}
