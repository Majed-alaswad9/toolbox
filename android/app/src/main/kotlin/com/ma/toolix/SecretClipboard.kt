package com.ma.toolix

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.PersistableBundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Copies a generated password without showing it in the clipboard preview. */
internal class SecretClipboard(context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.ma.toolix/clipboard")

    init {
        channel.setMethodCallHandler { call, result ->
            val secret = call.arguments as? String
            when {
                call.method != "copySecret" -> result.notImplemented()
                secret == null -> result.error("arguments", null, null)
                else -> try {
                    val clip = ClipData.newPlainText("", secret)
                    // The name of ClipDescription.EXTRA_IS_SENSITIVE, a constant
                    // since Android 13. Earlier versions ignore it.
                    clip.description.extras = PersistableBundle().apply {
                        putBoolean("android.content.extra.IS_SENSITIVE", true)
                    }
                    context.getSystemService(ClipboardManager::class.java).setPrimaryClip(clip)
                    result.success(null)
                } catch (error: RuntimeException) {
                    // Some devices restrict the clipboard. The secret stays out of the error.
                    result.error("clipboard", null, null)
                }
            }
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
