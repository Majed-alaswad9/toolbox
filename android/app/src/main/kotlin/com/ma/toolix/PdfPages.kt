package com.ma.toolix

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import android.os.StatFs
import android.system.ErrnoException
import android.system.OsConstants
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException

/**
 * Renders PDF pages with the system's PdfRenderer. Runs on the channel's
 * serial background queue, so one open document is enough. Sizes are in
 * points with the page's own rotation applied.
 */
internal class PdfPages : MethodChannel.MethodCallHandler {
    private var path: String? = null
    private var descriptor: ParcelFileDescriptor? = null
    private var renderer: PdfRenderer? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val target = call.argument<String>("target")
        try {
            when (call.method) {
                "open" -> result.success(describe(open(source(call))))
                "render" -> result.success(render(call, target))
                "close" -> {
                    if (path == call.argument<String>("source")) close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (_: SecurityException) {
            // Password protection. PdfRenderer cannot unlock files.
            close()
            result.error("locked", null, null)
        } catch (_: IllegalArgumentException) {
            result.error("unsupported", null, null)
        } catch (_: OutOfMemoryError) {
            result.error("tooLarge", null, null)
        } catch (error: Exception) {
            val full = generateSequence<Throwable>(error) { it.cause }
                .any { it is ErrnoException && it.errno == OsConstants.ENOSPC } ||
                target != null && runCatching {
                    StatFs(File(target).parent!!).availableBytes == 0L
                }.getOrDefault(false)
            // PdfRenderer reports a damaged or foreign file as an IOException.
            if (!full && call.method == "open") close()
            result.error(
                if (full) "ENOSPC" else if (error is IOException) "unsupported" else "io",
                null, null
            )
        }
    }

    private fun source(call: MethodCall) = requireNotNull(call.argument<String>("source"))

    private fun open(source: String): PdfRenderer {
        renderer?.let { if (path == source) return it }
        close()
        val file = ParcelFileDescriptor.open(File(source), ParcelFileDescriptor.MODE_READ_ONLY)
        try {
            renderer = PdfRenderer(file)
        } catch (error: Exception) {
            file.close()
            throw error
        }
        descriptor = file
        path = source
        return renderer!!
    }

    private fun describe(document: PdfRenderer): Map<String, Any> {
        val sizes = DoubleArray(document.pageCount * 2)
        for (index in 0 until document.pageCount) {
            document.openPage(index).use {
                sizes[index * 2] = it.width.toDouble()
                sizes[index * 2 + 1] = it.height.toDouble()
            }
        }
        return mapOf("sizes" to sizes)
    }

    /** Writes [target], or returns the encoded bytes when there is none. */
    private fun render(call: MethodCall, target: String?): ByteArray? {
        val document = open(source(call))
        val index = requireNotNull(call.argument<Int>("page"))
        val width = requireNotNull(call.argument<Int>("width"))
        val height = requireNotNull(call.argument<Int>("height"))
        val png = call.argument<String>("format") == "png"
        val quality = call.argument<Int>("quality") ?: 90
        require(index in 0 until document.pageCount)
        require(width in 1..MAX_EDGE && height in 1..MAX_EDGE && quality in 1..100)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        try {
            // Pages without a background are transparent. Paper is white.
            bitmap.eraseColor(Color.WHITE)
            document.openPage(index).use {
                it.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            }
            val format = if (png) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
            if (target == null) {
                val bytes = ByteArrayOutputStream()
                check(bitmap.compress(format, quality, bytes))
                return bytes.toByteArray()
            }
            val file = File(target)
            if (file.exists()) throw IOException("Target exists")
            FileOutputStream(file).use {
                if (!bitmap.compress(format, quality, it)) throw IOException("Encoder failed")
                it.fd.sync()
            }
            return null
        } finally {
            bitmap.recycle()
        }
    }

    fun close() {
        runCatching { renderer?.close() }
        runCatching { descriptor?.close() }
        renderer = null
        descriptor = null
        path = null
    }

    private companion object {
        const val MAX_EDGE = 4096
    }
}
