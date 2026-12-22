package com.ma.toolix

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** A class of its own, so it can't clash with the providers of plugins. */
class SavedFiles : FileProvider()

/** Shows a saved copy in another app, which may only read it. */
internal class FileOpener(activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.ma.toolix/files")

    init {
        channel.setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            when {
                call.method != "open" -> result.notImplemented()
                path == null || !File(path).isFile -> result.error("io", null, null)
                else -> try {
                    val uri = FileProvider.getUriForFile(
                        activity, "${activity.packageName}.files", File(path)
                    )
                    activity.startActivity(
                        Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, call.argument<String>("mime") ?: "*/*")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    )
                    result.success(null)
                } catch (_: ActivityNotFoundException) {
                    result.error("noApp", null, null)
                } catch (_: RuntimeException) {
                    // An app can refuse, and a path outside the folder is not shared.
                    result.error("io", null, null)
                }
            }
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
