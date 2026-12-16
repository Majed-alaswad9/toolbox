package com.ma.toolix

import android.annotation.TargetApi
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.graphics.Paint
import android.media.ExifInterface
import android.os.Build
import android.os.StatFs
import android.system.ErrnoException
import android.system.OsConstants
import android.util.Size
import androidx.heifwriter.HeifWriter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Runs on the channel's serial background queue. Only paths cross the channel.
 * Sizes always describe the photo as displayed, after EXIF rotation.
 */
internal class ImageCodec : MethodChannel.MethodCallHandler {
    private class Decoded(val bitmap: Bitmap, val orientation: Int, val size: Size, val mimeType: String)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "canWriteHeic") {
            val path = requireNotNull(call.argument<String>("target"))
            return result.success(Build.VERSION.SDK_INT >= 29 && probeHeic(File(path)))
        }
        if (call.method != "preview" && call.method != "encode") return result.notImplemented()
        val target = call.argument<String>("target")
        try {
            val source = requireNotNull(call.argument<String>("source"))
            val output = File(requireNotNull(target))
            if (call.method == "preview") {
                val edge = requireNotNull(call.argument<Int>("edge"))
                require(edge in 1..MAX_EDGE)
                val photo = write(source, output, null, 96) { within(it, edge) }
                result.success(mapOf(
                    "width" to photo.size.width,
                    "height" to photo.size.height,
                    "mimeType" to photo.mimeType
                ))
            } else {
                val width = requireNotNull(call.argument<Int>("width"))
                val height = requireNotNull(call.argument<Int>("height"))
                val quality = requireNotNull(call.argument<Int>("quality"))
                val format = call.argument<String>("format")
                require(format == "jpg" || format == "png" || format == "heic")
                require(width in 1..MAX_EDGE && height in 1..MAX_EDGE && quality in 1..100)
                write(source, output, format, quality) {
                    require(width <= it.width && height <= it.height)
                    Size(width, height)
                }
                result.success(null)
            }
        } catch (_: IllegalArgumentException) {
            result.error("unsupported", null, null)
        } catch (_: OutOfMemoryError) {
            result.error("tooLarge", null, null)
        } catch (error: Exception) {
            val full = generateSequence<Throwable>(error) { it.cause }
                .any { it is ErrnoException && it.errno == OsConstants.ENOSPC } ||
                runCatching { StatFs(File(target!!).parent!!).availableBytes == 0L }.getOrDefault(false)
            val malformed = Build.VERSION.SDK_INT >= 28 && error is ImageDecoder.DecodeException
            result.error(if (full) "ENOSPC" else if (malformed) "unsupported" else "io", null, null)
        }
    }

    /** A null [extension] keeps the source's kind, so previews show transparency. */
    private fun write(source: String, output: File, extension: String?, quality: Int, fit: (Size) -> Size): Decoded {
        var target = Size(1, 1)
        val choose = { size: Size -> fit(size).also { target = it } }
        val photo = if (Build.VERSION.SDK_INT >= 28) decode(File(source), choose) else decodeLegacy(source, choose)
        try {
            val asPng = extension == "png" || (extension == null && photo.mimeType == "image/png")
            val image = render(photo, target, asPng)
            try {
                // The Dart caller supplies a fresh name inside its own workspace.
                if (!output.createNewFile()) throw IOException()
                if (extension == "heic") {
                    require(Build.VERSION.SDK_INT >= 29)
                    writeHeic(image, output, quality)
                    return photo
                }
                val format = if (asPng) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
                output.outputStream().buffered().use {
                    if (!image.compress(format, quality, it)) throw IOException()
                }
            } finally {
                if (image !== photo.bitmap) image.recycle()
            }
        } finally {
            photo.bitmap.recycle()
        }
        return photo
    }

    // A listed HEVC codec alone doesn't guarantee a working HEIF writer.
    @TargetApi(29)
    private fun probeHeic(file: File): Boolean = runCatching {
        if (!file.createNewFile()) return false
        val sample = Bitmap.createBitmap(512, 512, Bitmap.Config.ARGB_8888)
        try {
            writeHeic(sample, file, 92)
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.path, bounds)
            bounds.outWidth == 512 && bounds.outHeight == 512
        } finally {
            sample.recycle()
            file.delete()
        }
    }.getOrDefault(false)

    @TargetApi(29)
    private fun writeHeic(image: Bitmap, file: File, quality: Int) {
        HeifWriter.Builder(file.path, image.width, image.height, HeifWriter.INPUT_MODE_BITMAP)
            .setQuality(quality).build().use { writer ->
                writer.start()
                writer.addBitmap(image)
                writer.stop(15000)
            }
    }

    @TargetApi(28)
    private fun decode(file: File, fit: (Size) -> Size): Decoded {
        var size = Size(1, 1)
        lateinit var mimeType: String
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
            require(!info.isAnimated && info.mimeType in setOf("image/jpeg", "image/png", "image/heif", "image/heic"))
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            size = info.size
            mimeType = info.mimeType
            val target = fit(size)
            decoder.setTargetSize(target.width, target.height)
        }
        return Decoded(bitmap, ExifInterface.ORIENTATION_NORMAL, size, mimeType)
    }

    private fun decodeLegacy(path: String, fit: (Size) -> Size): Decoded {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, options)
        val mimeType = requireNotNull(options.outMimeType)
        val png = mimeType == "image/png"
        require(png || mimeType == "image/jpeg")
        require(options.outWidth > 0 && options.outHeight > 0)
        val orientation = if (png) 1 else ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)
        val size = if (orientation in 5..8) Size(options.outHeight, options.outWidth)
            else Size(options.outWidth, options.outHeight)
        val target = fit(size)
        // Keep the sampled bitmap bounded on older phones without going below the target.
        val longest = max(size.width, size.height)
        options.inSampleSize = 1
        while (longest / (options.inSampleSize * 2) >= max(target.width, target.height)) options.inSampleSize *= 2
        options.inJustDecodeBounds = false
        return Decoded(requireNotNull(BitmapFactory.decodeFile(path, options)), orientation, size, mimeType)
    }

    private fun within(size: Size, edge: Int): Size {
        val scale = minOf(1.0, edge.toDouble() / max(size.width, size.height))
        return Size(max(1, (size.width * scale).roundToInt()), max(1, (size.height * scale).roundToInt()))
    }

    private fun render(photo: Decoded, target: Size, keepAlpha: Boolean): Bitmap {
        val source = photo.bitmap
        val orientation = photo.orientation
        if ((keepAlpha || !source.hasAlpha()) && orientation == 1 &&
            source.width == target.width && source.height == target.height) return source
        val swap = orientation in 5..8
        val matrix = Matrix().apply {
            setTranslate(-source.width / 2f, -source.height / 2f)
            if (orientation in listOf(2, 4, 5, 7)) postScale(-1f, 1f)
            postRotate(when (orientation) {
                3, 4 -> 180f
                6, 7 -> 90f
                5, 8 -> -90f
                else -> 0f
            })
            postScale(
                target.width.toFloat() / (if (swap) source.height else source.width),
                target.height.toFloat() / (if (swap) source.width else source.height)
            )
            postTranslate(target.width / 2f, target.height / 2f)
        }
        return Bitmap.createBitmap(target.width, target.height, Bitmap.Config.ARGB_8888).also {
            Canvas(it).apply {
                if (!keepAlpha) drawColor(Color.WHITE)
                drawBitmap(source, matrix, Paint(Paint.FILTER_BITMAP_FLAG))
            }
        }
    }

    private companion object {
        const val MAX_EDGE = 4096
    }
}
