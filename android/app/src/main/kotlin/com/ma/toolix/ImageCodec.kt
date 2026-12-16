package com.ma.toolix

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.annotation.TargetApi
import android.content.Context
import io.flutter.FlutterInjector
import java.nio.FloatBuffer
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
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
 * Runs on the channel's serial background queue. Only paths, settings and bounded model tensors cross the channel.
 * Sizes always describe the photo as displayed, after EXIF rotation.
 */
internal class ImageCodec(private val context: Context) : MethodChannel.MethodCallHandler {
    /**
     * [covers] is the part of the displayed photo, in full-size pixels, that
     * [bitmap] holds. [region] is the part to write.
     */
    private class Decoded(
        val bitmap: Bitmap,
        val orientation: Int,
        val size: Size,
        val mimeType: String,
        val covers: RectF,
        val region: RectF
    )

    /** What to write: a region of the displayed photo, scaled to a size. */
    private class Plan(val region: Rect, val target: Size)

    private class Rotation(
        val turns: Int, val radians: Double, val zoom: Double,
        val flipX: Boolean, val flipY: Boolean
    )

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "canWriteHeic") {
            val path = requireNotNull(call.argument<String>("target"))
            return result.success(Build.VERSION.SDK_INT >= 29 && probeHeic(File(path)))
        }

        val target = call.argument<String>("target")
        try {
            if (call.method == "segment") {
                val input = requireNotNull(call.argument<FloatArray>("input"))
                return result.success(segment(input))
            }
            if (call.method != "preview" && call.method != "encode") return result.notImplemented()
            val source = requireNotNull(call.argument<String>("source"))
            val output = File(requireNotNull(target))
            if (call.method == "preview") {
                val edge = requireNotNull(call.argument<Int>("edge"))
                require(edge in 1..MAX_EDGE)
                val photo = write(source, output, null, 96) {
                    Plan(Rect(0, 0, it.width, it.height), within(it, edge))
                }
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
                val crop = call.argument<Int>("cropLeft")?.let {
                    val top = requireNotNull(call.argument<Int>("cropTop"))
                    Rect(
                        it, top,
                        it + requireNotNull(call.argument<Int>("cropWidth")),
                        top + requireNotNull(call.argument<Int>("cropHeight"))
                    )
                }
                val turns = call.argument<Int>("quarterTurns") ?: 0
                val radians = call.argument<Double>("radians") ?: 0.0
                val zoom = call.argument<Double>("zoom") ?: 1.0
                require(turns in 0..3 && kotlin.math.abs(radians) <= Math.PI / 4 && zoom in 1.0..4097.0)
                val rotation = Rotation(
                    turns, radians, zoom,
                    call.argument<Boolean>("flipX") ?: false,
                    call.argument<Boolean>("flipY") ?: false
                )
                write(source, output, format, quality, rotation, call) {
                    val region = crop ?: Rect(0, 0, it.width, it.height)
                    require(region.left >= 0 && region.top >= 0 && !region.isEmpty)
                    require(region.right <= it.width && region.bottom <= it.height)
                    require(width <= region.width() && height <= region.height())
                    Plan(region, Size(width, height))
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

    /** Run only the first (fused) saliency output. The environment is process-wide. */
    private fun segment(input: FloatArray): FloatArray {
        require(input.size == 3 * 320 * 320)
        val key = FlutterInjector.instance().flutterLoader()
            .getLookupKeyForAsset("assets/models/u2netp.onnx")
        val model = context.assets.open(key).use { it.readBytes() }
        val env = OrtEnvironment.getEnvironment()
        OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(2)
            env.createSession(model, options).use { session ->
                val shape = longArrayOf(1, 3, 320, 320)
                OnnxTensor.createTensor(env, FloatBuffer.wrap(input), shape).use { tensor ->
                    val inputs = mapOf(session.inputNames.first() to tensor)
                    session.run(inputs, setOf(session.outputNames.first())).use { outputs ->
                        val values = (outputs[0] as OnnxTensor).floatBuffer
                        return FloatArray(values.remaining()).also { values.get(it) }
                    }
                }
            }
        }
    }

    /** A null [extension] keeps the source's kind, so previews show transparency. */
    private fun write(source: String, output: File, extension: String?, quality: Int, rotation: Rotation? = null, call: MethodCall? = null, plan: (Size) -> Plan): Decoded {
        var target = Size(1, 1)
        val choose = { size: Size -> plan(size).also { target = it.target } }
        val photo = if (Build.VERSION.SDK_INT >= 28) decode(File(source), choose) else decodeLegacy(source, choose)
        try {
            val asPng = extension == "png" || (extension == null && photo.mimeType == "image/png")
            val image = render(photo, target, asPng, rotation)
            try {
                call?.argument<String>("stamp")?.let { drawStamp(image, it, call) }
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

    private fun drawStamp(image: Bitmap, path: String, call: MethodCall) {
        val x = requireNotNull(call.argument<Int>("stampLeft"))
        val y = requireNotNull(call.argument<Int>("stampTop"))
        val width = requireNotNull(call.argument<Int>("stampWidth"))
        val height = requireNotNull(call.argument<Int>("stampHeight"))
        val opacity = requireNotNull(call.argument<Int>("stampOpacity"))
        require(x >= 0 && y >= 0 && width in 1..(image.width - x) &&
            height in 1..(image.height - y) && opacity in 1..100)
        val stamp = requireNotNull(BitmapFactory.decodeFile(path))
        try {
            val paint = Paint(Paint.FILTER_BITMAP_FLAG).apply { alpha = (opacity * 2.55).roundToInt() }
            Canvas(image).drawBitmap(stamp, null, Rect(x, y, x + width, y + height), paint)
        } finally {
            stamp.recycle()
        }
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

    /**
     * The decoder applies EXIF rotation, then scales, then crops, so only the
     * kept region is ever allocated.
     */
    @TargetApi(28)
    private fun decode(file: File, plan: (Size) -> Plan): Decoded {
        var size = Size(1, 1)
        lateinit var mimeType: String
        lateinit var region: Rect
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
            require(!info.isAnimated && info.mimeType in setOf("image/jpeg", "image/png", "image/heif", "image/heic"))
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            size = info.size
            mimeType = info.mimeType
            val (crop, target) = plan(size).let { it.region to it.target }
            region = crop
            if (crop.width() == size.width && crop.height() == size.height) {
                decoder.setTargetSize(target.width, target.height)
                return@decodeBitmap
            }
            val scaleX = target.width.toDouble() / crop.width()
            val scaleY = target.height.toDouble() / crop.height()
            val full = Size(
                max(target.width, (size.width * scaleX).roundToInt()),
                max(target.height, (size.height * scaleY).roundToInt())
            )
            val left = (crop.left * scaleX).roundToInt().coerceIn(0, full.width - target.width)
            val top = (crop.top * scaleY).roundToInt().coerceIn(0, full.height - target.height)
            decoder.setTargetSize(full.width, full.height)
            decoder.setCrop(Rect(left, top, left + target.width, top + target.height))
        }
        // The bitmap is the region at its final size, so drawing it is exact.
        val exact = RectF(region)
        return Decoded(bitmap, ExifInterface.ORIENTATION_NORMAL, size, mimeType, exact, exact)
    }

    private fun decodeLegacy(path: String, plan: (Size) -> Plan): Decoded {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, options)
        val mimeType = requireNotNull(options.outMimeType)
        val png = mimeType == "image/png"
        require(png || mimeType == "image/jpeg")
        require(options.outWidth > 0 && options.outHeight > 0)
        val orientation = if (png) 1 else ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)
        val size = if (orientation in 5..8) Size(options.outHeight, options.outWidth)
            else Size(options.outWidth, options.outHeight)
        val chosen = plan(size)
        val target = chosen.target
        // Keep the sampled bitmap bounded on older phones without going below the target.
        val scale = max(
            target.width.toDouble() / chosen.region.width(),
            target.height.toDouble() / chosen.region.height()
        )
        options.inSampleSize = 1
        while (1.0 / (options.inSampleSize * 2) >= scale) options.inSampleSize *= 2
        options.inJustDecodeBounds = false
        return Decoded(
            requireNotNull(BitmapFactory.decodeFile(path, options)), orientation, size, mimeType,
            RectF(0f, 0f, size.width.toFloat(), size.height.toFloat()), RectF(chosen.region)
        )
    }

    private fun within(size: Size, edge: Int): Size {
        val scale = minOf(1.0, edge.toDouble() / max(size.width, size.height))
        return Size(max(1, (size.width * scale).roundToInt()), max(1, (size.height * scale).roundToInt()))
    }

    private fun render(photo: Decoded, target: Size, keepAlpha: Boolean, rotation: Rotation?): Bitmap {
        val turns = rotation?.turns ?: 0
        val source = photo.bitmap
        val orientation = photo.orientation
        val (covers, region) = photo.covers to photo.region
        if (rotation == null && (keepAlpha || !source.hasAlpha()) && orientation == 1 && covers == region &&
            source.width == target.width && source.height == target.height) return source
        val output = if (turns % 2 == 0) target else Size(target.height, target.width)
        val swap = orientation in 5..8
        val shownWidth = if (swap) source.height else source.width
        val shownHeight = if (swap) source.width else source.height
        val matrix = Matrix().apply {
            setTranslate(-source.width / 2f, -source.height / 2f)
            if (orientation in listOf(2, 4, 5, 7)) postScale(-1f, 1f)
            postRotate(when (orientation) {
                3, 4 -> 180f
                6, 7 -> 90f
                5, 8 -> -90f
                else -> 0f
            })
            // Upright bitmap pixels, then full-size photo pixels, then the
            // region scaled to the target.
            postTranslate(shownWidth / 2f, shownHeight / 2f)
            postScale(covers.width() / shownWidth, covers.height() / shownHeight)
            postTranslate(covers.left - region.left, covers.top - region.top)
            postScale(target.width / region.width(), target.height / region.height())
            if (rotation != null) {
                postTranslate(-target.width / 2f, -target.height / 2f)
                postScale(rotation.zoom.toFloat(), rotation.zoom.toFloat())
                postRotate(turns * 90f + Math.toDegrees(rotation.radians).toFloat())
                if (rotation.flipX || rotation.flipY) {
                    postScale(if (rotation.flipX) -1f else 1f, if (rotation.flipY) -1f else 1f)
                }
                postTranslate(output.width / 2f, output.height / 2f)
            }
        }
        return Bitmap.createBitmap(output.width, output.height, Bitmap.Config.ARGB_8888).also {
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
