package com.ma.toolix

import android.content.Context
import android.graphics.Matrix
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.media3.common.audio.SonicAudioProcessor
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.Size
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.MatrixTransformation
import androidx.media3.transformer.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.roundToInt

@UnstableApi
class VideoProcessor(private val context: Context, messenger: BinaryMessenger) {
    private val reader = Executors.newSingleThreadExecutor()
    private val channel = MethodChannel(messenger, "com.ma.toolix/video")
    private var active: Transformer? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        when (call.method) {
            "inspect", "conversionInfo" -> {
                val path = call.argument<String>("input")!!
                reader.execute {
                    try {
                        reply.success(dimensions(path, call.method == "conversionInfo"))
                    } catch (_: Exception) {
                        reply.error("unsupported", null, null)
                    }
                }
            }
            "compress", "resize", "convert" -> {
                if (pending != null) return reply.error("busy", null, null)
                pending = reply
                try {
                    start(call)
                } catch (e: Exception) {
                    finish("unsupported")
                }
            }
            "progress" -> {
                val holder = ProgressHolder()
                val available = active?.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE
                reply.success(if (available) holder.progress / 100.0 else null)
            }
            "cancel" -> {
                cancel()
                reply.success(null)
            }
            else -> reply.notImplemented()
        }
    }

    private fun dimensions(path: String, conversion: Boolean): Map<String, Any> {
        val metadata = MediaMetadataRetriever()
        try {
            metadata.setDataSource(path)
            fun number(key: Int) = metadata.extractMetadata(key)?.toIntOrNull() ?: 0
            val width = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val height = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            val rotated = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION) % 180 != 0
            val size = mapOf("width" to if (rotated) height else width, "height" to if (rotated) width else height)
            if (!conversion) return size
            val audio = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) == "yes"
            return size + mapOf("audio" to audio, "formats" to VideoMuxers.formats(audio))
        } finally {
            metadata.release()
        }
    }

    private fun configureEncoding(call: MethodCall, item: EditedMediaItem.Builder, builder: Transformer.Builder) {
        if (call.method == "convert") {
            val format = call.argument<String>("format")
            require(format == "mp4" || format == "webm")
            if (format == "webm") {
                builder.setMuxerFactory(VideoMuxers.webm)
                    .setPortraitEncodingEnabled(true)
                    .setVideoMimeType(MimeTypes.VIDEO_VP8)
                    .setAudioMimeType(MimeTypes.AUDIO_OPUS)
                // Opus expects 48 kHz even when the source AAC is 44.1 kHz.
                val resample = SonicAudioProcessor()
                resample.setOutputSampleRateHz(48_000)
                item.setEffects(Effects(listOf(resample), emptyList()))
            }
            return
        }
        val (effect, bitrate) = if (call.method == "resize") {
            val width = call.argument<Int>("width")!!
            val height = call.argument<Int>("height")!!
            val rate = (width.toLong() * height * 5).coerceIn(300_000L, 40_000_000L)
            Resize(width, height) to rate.toInt()
        } else when (call.argument<String>("quality")) {
            "small" -> LimitSize(360) to 500_000
            "balanced" -> LimitSize(540) to 1_200_000
            "clear" -> LimitSize(720) to 2_500_000
            else -> throw IllegalArgumentException()
        }
        item.setEffects(Effects(emptyList(), listOf(effect)))
        val encoder = DefaultEncoderFactory.Builder(context)
            .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(bitrate).build())
            .build()
        builder.setEncoderFactory(encoder)
    }

    private fun start(call: MethodCall) {
        val source = MediaItem.fromUri(Uri.fromFile(File(call.argument<String>("input")!!)))
        val item = EditedMediaItem.Builder(source)
        val builder = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
        configureEncoding(call, item, builder)
        val transformer = builder
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    finish(if (exportResult.videoFrameCount > 0) null else "unsupported")
                }

                override fun onError(composition: Composition, exportResult: ExportResult, e: ExportException) {
                    val full = generateSequence<Throwable>(e) { it.cause }
                        .any { it.message?.contains("ENOSPC") == true || it.message?.contains("No space left") == true }
                    finish(if (full) "ENOSPC" else "unsupported")
                }
            }).build()
        active = transformer
        transformer.start(item.build(), call.argument<String>("output")!!)
    }

    private fun finish(error: String?) {
        val result = pending ?: return
        pending = null
        active = null
        if (error == null) result.success(null) else result.error(error, null, null)
    }

    private fun cancel() {
        try {
            active?.cancel()
        } finally {
            finish("cancelled")
        }
    }

    fun dispose() {
        reader.shutdown()
        channel.setMethodCallHandler(null)
        cancel()
    }

    // Media3 may apply the rotation metadata after scaling.
    private class Resize(val width: Int, val height: Int) : MatrixTransformation {
        private val identity = Matrix()
        override fun getMatrix(presentationTimeUs: Long) = identity
        override fun configure(inputWidth: Int, inputHeight: Int): Size =
            if ((inputWidth > inputHeight) == (width > height)) Size(width, height)
            else Size(height, width)
    }

    // Normalized coordinates stay unchanged. Only the render target shrinks.
    private class LimitSize(private val side: Int) : MatrixTransformation {
        private val identity = Matrix()
        override fun getMatrix(presentationTimeUs: Long) = identity
        override fun configure(inputWidth: Int, inputHeight: Int): Size {
            val scale = minOf(1.0, side.toDouble() / minOf(inputWidth, inputHeight))
            fun even(n: Int) = (n * scale / 2).roundToInt().coerceAtLeast(1) * 2
            return Size(even(inputWidth), even(inputHeight))
        }
    }
}
