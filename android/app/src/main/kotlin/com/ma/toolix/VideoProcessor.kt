package com.ma.toolix

import android.content.Context
import android.graphics.Matrix
import android.media.MediaExtractor
import android.media.metrics.LogSessionId
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.audio.SonicAudioProcessor
import androidx.media3.common.audio.ToInt16PcmAudioProcessor
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.Clock
import androidx.media3.common.util.Size
import androidx.media3.common.util.UnstableApi
import androidx.media3.common.GlTextureInfo
import androidx.media3.common.VideoFrameProcessingException
import androidx.media3.common.util.GlRect
import androidx.media3.effect.ByteBufferGlEffect
import androidx.media3.effect.LanczosResample
import androidx.media3.effect.MatrixTransformation
import androidx.media3.effect.Presentation
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import java.io.BufferedOutputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import androidx.media3.transformer.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.floor
import kotlin.math.roundToInt
import kotlin.math.roundToLong

@UnstableApi
class VideoProcessor(private val context: Context, messenger: BinaryMessenger) {
    private val reader = Executors.newSingleThreadExecutor()
    private val channel = MethodChannel(messenger, "com.ma.toolix/video")
    private var active: Transformer? = null
    private var pending: MethodChannel.Result? = null
    private var frames: GifFrames? = null
    private var wav: WavWriter? = null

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
            "details" -> {
                val path = call.argument<String>("input")!!
                reader.execute {
                    try {
                        reply.success(details(path))
                    } catch (e: Exception) {
                        reply.error(if (full(e)) "ENOSPC" else "unsupported", null, null)
                    }
                }
            }
            "audioInfo" -> {
                val path = call.argument<String>("input")!!
                reader.execute {
                    try {
                        reply.success(audioInfo(path))
                    } catch (_: Exception) {
                        reply.error("unsupported", null, null)
                    }
                }
            }
            "compress", "resize", "convert", "gif", "audio", "merge" -> {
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
            val duration = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            val size = mapOf(
                "width" to if (rotated) height else width,
                "height" to if (rotated) width else height,
                "duration" to duration.coerceAtMost(Int.MAX_VALUE.toLong()).toInt(),
            )
            if (!conversion) return size
            val audio = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) == "yes"
            return size + mapOf("audio" to audio, "formats" to VideoMuxers.formats(audio))
        } finally {
            metadata.release()
        }
    }

    /**
     * The first picture and sound tracks: display size, length, codecs, the
     * average frame rate and whether the picture is HDR.
     */
    private fun details(path: String): Map<String, Any> {
        val extractor = MediaExtractor()
        val metadata = MediaMetadataRetriever()
        try {
            extractor.setDataSource(path)
            metadata.setDataSource(path)
            var video: MediaFormat? = null
            var audio: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/") && video == null) video = format
                if (mime.startsWith("audio/") && audio == null) audio = format
            }
            val picture = requireNotNull(video)
            val size = dimensions(path, false)
            val duration = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
                ?: (picture.getLong(MediaFormat.KEY_DURATION) / 1000)
            val result = mutableMapOf<String, Any>(
                "width" to size["width"]!!,
                "height" to size["height"]!!,
                "duration" to duration.coerceAtMost(Int.MAX_VALUE.toLong()).toInt(),
                "codec" to picture.getString(MediaFormat.KEY_MIME)!!,
            )
            frameRate(picture, metadata, duration)?.let { result["frameRate"] = it }
            val transfer = if (picture.containsKey(MediaFormat.KEY_COLOR_TRANSFER)) {
                picture.getInteger(MediaFormat.KEY_COLOR_TRANSFER)
            } else null
            result["hdr"] = transfer == MediaFormat.COLOR_TRANSFER_ST2084 ||
                transfer == MediaFormat.COLOR_TRANSFER_HLG ||
                picture.getString(MediaFormat.KEY_MIME) == MimeTypes.VIDEO_DOLBY_VISION
            if (audio != null) {
                result["audioCodec"] = audio.getString(MediaFormat.KEY_MIME)!!
                result["sampleRate"] = audio.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                result["channels"] = audio.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            }
            return result
        } finally {
            extractor.release()
            metadata.release()
        }
    }

    /** The container's frame rate, or frames over length where it has none. */
    private fun frameRate(format: MediaFormat, metadata: MediaMetadataRetriever, durationMs: Long): Double? {
        if (format.containsKey(MediaFormat.KEY_FRAME_RATE)) {
            val rate = try {
                format.getFloat(MediaFormat.KEY_FRAME_RATE).toDouble()
            } catch (_: ClassCastException) {
                format.getInteger(MediaFormat.KEY_FRAME_RATE).toDouble()
            }
            if (rate > 0) return rate
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && durationMs > 0) {
            val frames = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_FRAME_COUNT)?.toLongOrNull()
            if (frames != null && frames > 0) return frames * 1000.0 / durationMs
        }
        return null
    }

    /** The first sound track, and whether the file also has a picture. */
    private fun audioInfo(path: String): Map<String, Any> {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            var audio: MediaFormat? = null
            var video = false
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/")) video = true
                else if (mime.startsWith("audio/") && audio == null) audio = format
            }
            val track = audio ?: return mapOf("audio" to false, "video" to video)
            val duration = if (track.containsKey(MediaFormat.KEY_DURATION)) {
                track.getLong(MediaFormat.KEY_DURATION) / 1000
            } else 0L
            return mapOf(
                "audio" to true,
                "video" to video,
                "aac" to (track.getString(MediaFormat.KEY_MIME) == MimeTypes.AUDIO_AAC),
                "duration" to duration.coerceAtMost(Int.MAX_VALUE.toLong()).toInt(),
                "rate" to track.getInteger(MediaFormat.KEY_SAMPLE_RATE),
                "channels" to track.getInteger(MediaFormat.KEY_CHANNEL_COUNT),
            )
        } finally {
            extractor.release()
        }
    }

    private fun configureEncoding(call: MethodCall, item: EditedMediaItem.Builder, builder: Transformer.Builder) {
        if (call.method == "audio") {
            item.setRemoveVideo(true)
            // The in-app MP4 muxer reserves about 400 KB for a front header,
            // which would dwarf a short sound file. MediaMuxer adds none.
            builder.setMuxerFactory(FrameworkMuxer.Factory())
            val decoders = DefaultDecoderFactory.Builder(context).build()
            val decodedOnly = if (call.hasArgument("end")) {
                builder.setAssetLoaderFactory(
                    ExoPlayerAssetLoader.Factory(context, decoders, Clock.DEFAULT, soundSources(context))
                )
                null
            } else DecodedOnly(decoders).also {
                builder.setAssetLoaderFactory(DefaultAssetLoaderFactory(context, it, Clock.DEFAULT, null))
            }
            call.argument<Int>("bitrate")?.let { bitrate ->
                val settings = AudioEncoderSettings.Builder().setBitrate(bitrate).build()
                builder.setEncoderFactory(
                    DefaultEncoderFactory.Builder(context).setRequestedAudioEncoderSettings(settings).build()
                )
            }
            wav = call.argument<String>("wav")?.let(::WavWriter)
            // An effect would force AAC that is only copied to be encoded again.
            if (copiesAac(call)) return
            // Decoders may give float samples. WAV here is 16-bit PCM.
            item.setEffects(Effects(listOfNotNull(decodedOnly, ToInt16PcmAudioProcessor(), wav), emptyList()))
            return
        }
        if (call.method == "gif") {
            val width = call.argument<Int>("width")!!
            val height = call.argument<Int>("height")!!
            val writer = GifFrames(call.argument<String>("frames")!!, width, height, call.argument<Int>("rate")!!)
            frames = writer
            item.setRemoveAudio(true).setEffects(
                Effects(emptyList(), listOf(LanczosResample.scaleToFit(width, height), ByteBufferGlEffect(writer)))
            )
            return
        }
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

    private fun copiesAac(call: MethodCall) =
        call.argument<String>("format") == "m4a" && call.argument<Boolean>("aac") == true

    private fun start(call: MethodCall) {
        if (call.method == "merge") return merge(call)
        val uri = Uri.fromFile(File(call.argument<String>("input")!!))
        val gif = call.method == "gif"
        // A GIF, and sound that is trimmed, use only a part of the file.
        val end = call.argument<Number>("end")
        val source = if (end == null) MediaItem.fromUri(uri) else clippedItem(
            call.argument<String>("input")!!, call.argument<Number>("start")!!.toLong(), end.toLong()
        )
        val item = EditedMediaItem.Builder(source)
        val builder = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
        configureEncoding(call, item, builder)
        val transformer = builder
            .addListener(listener(call)).build()
        active = transformer
        val output = call.argument<String>("output")!!
        if (gif) {
            // GIF frames are SDR. Tone-map HDR sources before reading pixels.
            val composition = Composition.Builder(EditedMediaItemSequence.Builder(item.build()).build())
                .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
                .build()
            transformer.start(composition, output)
        } else if (call.method == "audio") {
            // Copy AAC as it is into M4A. Other sound, and WAV capture, is decoded.
            val composition = Composition.Builder(EditedMediaItemSequence.Builder(item.build()).build())
                .setTransmuxAudio(copiesAac(call))
                .build()
            transformer.start(composition, output)
        } else {
            transformer.start(item.build(), output)
        }
    }

    /**
     * Plays the videos one after another in a frame of the given size. Each is
     * scaled to fit and centred on black. Videos without sound play silent.
     */
    private fun merge(call: MethodCall) {
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        val audio = call.argument<Boolean>("audio") == true
        val fit = Presentation.createForWidthAndHeight(width, height, Presentation.LAYOUT_SCALE_TO_FIT)
        val items = call.argument<List<String>>("inputs")!!.map { path ->
            EditedMediaItem.Builder(MediaItem.fromUri(Uri.fromFile(File(path))))
                .setRemoveAudio(!audio)
                .setEffects(Effects(emptyList(), listOf(fit)))
                .build()
        }
        require(items.size >= 2)
        val tracks = if (audio) setOf(C.TRACK_TYPE_AUDIO, C.TRACK_TYPE_VIDEO) else setOf(C.TRACK_TYPE_VIDEO)
        val composition = Composition.Builder(EditedMediaItemSequence.Builder(tracks).addItems(items).build())
            // Mixed HDR and SDR videos share one SDR output.
            .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
            .build()
        val bitrate = (width.toLong() * height * 5).coerceIn(300_000L, 40_000_000L).toInt()
        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setEncoderFactory(
                DefaultEncoderFactory.Builder(context)
                    .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(bitrate).build())
                    .build()
            )
            .addListener(listener(call)).build()
        active = transformer
        transformer.start(composition, call.argument<String>("output")!!)
    }

    private fun listener(call: MethodCall) = object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    if (call.method == "audio") {
                        val error = wav?.close()
                        finish(if (error != null) (if (full(error)) "ENOSPC" else "unsupported") else null)
                        return
                    }
                    val writer = frames
                    if (writer == null) {
                        finish(if (exportResult.videoFrameCount > 0) null else "unsupported")
                        return
                    }
                    val error = writer.close()
                    val times = writer.timestamps()
                    when {
                        error != null -> finish(if (full(error)) "ENOSPC" else "unsupported")
                        times.isEmpty() -> finish("unsupported")
                        else -> finish(null, mapOf("timestamps" to times))
                    }
                }

                override fun onError(composition: Composition, exportResult: ExportResult, e: ExportException) {
                    finish(if (full(e)) "ENOSPC" else "unsupported")
                }
            }

    private fun full(error: Throwable) = generateSequence(error) { it.cause }
        .any { it.message?.contains("ENOSPC") == true || it.message?.contains("No space left") == true }

    private fun finish(error: String?, value: Any? = null) {
        val result = pending ?: return
        pending = null
        active = null
        frames?.close()
        frames = null
        wav?.close()
        wav = null
        if (error == null) result.success(value) else result.error(error, null, null)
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

    /**
     * Receives upright frames after scaling and writes packed, top-down RGB
     * rows for the Dart GIF encoder, with each frame's time in milliseconds.
     * Keeps the first frame at or after each 1/[rate] slot from the first
     * frame. Media3's default frame dropping only approximates the rate.
     */
    private class GifFrames(path: String, private val width: Int, private val height: Int, rate: Int) :
        ByteBufferGlEffect.Processor<Unit> {
        private val period = 1_000_000.0 / rate
        private var origin = -1L
        private var slot = 0L
        private val out = BufferedOutputStream(FileOutputStream(path), 1 shl 16)
        private val pixels = ByteArray(width * 4)
        private val row = ByteArray(width * 3)
        private val times = mutableListOf<Long>()
        private var region = GlRect(width, height)
        private var closed = false
        private var failure: IOException? = null

        override fun configure(inputWidth: Int, inputHeight: Int): Size {
            // The decoder applies rotation metadata before effects. Refuse
            // sideways frames rather than squeeze them.
            if ((inputWidth - inputHeight > 2 && height > width) || (inputHeight - inputWidth > 2 && width > height)) {
                throw VideoFrameProcessingException("Unexpected frame orientation")
            }
            region = GlRect(inputWidth, inputHeight)
            return Size(width, height)
        }

        override fun getScaledRegion(presentationTimeUs: Long) = region

        @Synchronized
        override fun processImage(image: ByteBufferGlEffect.Image, presentationTimeUs: Long): ListenableFuture<Unit> {
            if (closed) return Futures.immediateFuture(Unit)
            if (origin < 0) origin = presentationTimeUs
            val elapsed = presentationTimeUs - origin
            if (elapsed < (slot * period).roundToLong()) return Futures.immediateFuture(Unit)
            slot = floor(elapsed / period).toLong() + 1
            if (image.width != width || image.height != height) {
                return Futures.immediateFailedFuture(VideoFrameProcessingException("Unexpected frame size"))
            }
            return try {
                val buffer = image.pixelBuffer.duplicate()
                val stride = width * 4
                // OpenGL rows start at the bottom of the picture.
                for (y in height - 1 downTo 0) {
                    buffer.position(y * stride)
                    buffer.get(pixels, 0, stride)
                    for (x in 0 until width) {
                        row[x * 3] = pixels[x * 4]
                        row[x * 3 + 1] = pixels[x * 4 + 1]
                        row[x * 3 + 2] = pixels[x * 4 + 2]
                    }
                    out.write(row)
                }
                times.add((presentationTimeUs + 500) / 1000)
                Futures.immediateFuture(Unit)
            } catch (e: IOException) {
                Futures.immediateFailedFuture(e)
            }
        }

        override fun finishProcessingAndBlend(outputFrame: GlTextureInfo, presentationTimeUs: Long, result: Unit) = Unit

        override fun release() {
            close()
        }

        @Synchronized
        fun timestamps(): List<Long> = times.toList()

        /** Flushes and closes the file once. Returns any failure to write. */
        @Synchronized
        fun close(): IOException? {
            if (!closed) {
                closed = true
                try {
                    out.close()
                } catch (e: IOException) {
                    failure = e
                }
            }
            return failure
        }
    }

    /**
     * Passes on only what the decoder gave. Decoders remove the silence that
     * MP3 and AAC encoders add around a sound. Transformer then finds less
     * sound than the file states and fills the rest with silence at the end,
     * which made copies longer and left a gap in joined files.
     */
    private class DecodedOnly(private val decoders: Codec.DecoderFactory) :
        BaseAudioProcessor(), Codec.DecoderFactory by decoders {
        /** Null while nothing is decoded, so nothing can be counted. */
        @Volatile
        private var decoded: AtomicLong? = null
        private var passed = 0L

        override fun createForAudioDecoding(format: Format, logSessionId: LogSessionId?): Codec {
            val count = AtomicLong()
            val codec = decoders.createForAudioDecoding(format, logSessionId)
            decoded = count
            return object : Codec by codec {
                // Called before the samples go on to the processors.
                override fun releaseOutputBuffer(render: Boolean) {
                    codec.outputBufferInfo?.let { count.addAndGet(it.size.toLong()) }
                    codec.releaseOutputBuffer(render)
                }
            }
        }

        override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat) = inputAudioFormat

        override fun queueInput(inputBuffer: ByteBuffer) {
            val end = inputBuffer.limit()
            val left = decoded?.let { it.get() - passed } ?: Long.MAX_VALUE
            val size = minOf(left, inputBuffer.remaining().toLong()).toInt()
            if (size > 0) {
                inputBuffer.limit(inputBuffer.position() + size)
                replaceOutputBuffer(size).put(inputBuffer).flip()
                passed += size
                inputBuffer.limit(end)
            }
            inputBuffer.position(end)
        }
    }

    /**
     * Passes 16-bit PCM through unchanged and writes it to a WAV file. The
     * header sizes are filled in when the export completes.
     */
    private class WavWriter(path: String) : BaseAudioProcessor() {
        private val file = RandomAccessFile(path, "rw")
        private var format: AudioProcessor.AudioFormat? = null
        private var bytes = 0L
        private var closed = false
        private var failure: IOException? = null

        override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
            val known = format
            if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT || (known != null && known != inputAudioFormat)) {
                throw AudioProcessor.UnhandledAudioFormatException(inputAudioFormat)
            }
            format = inputAudioFormat
            return inputAudioFormat
        }

        // Stay in the chain even though the samples are unchanged.
        override fun isActive() = true

        override fun queueInput(inputBuffer: ByteBuffer) {
            val size = inputBuffer.remaining()
            if (size == 0) return
            val chunk = ByteArray(size)
            inputBuffer.duplicate().get(chunk)
            write(chunk)
            replaceOutputBuffer(size).put(inputBuffer).flip()
        }

        @Synchronized
        private fun write(chunk: ByteArray) {
            if (closed || failure != null) return
            try {
                if (bytes == 0L) file.write(ByteArray(HEADER))
                file.write(chunk)
                bytes += chunk.size
            } catch (e: IOException) {
                failure = e
            }
        }

        /** Completes the header once and closes the file. Returns any write failure. */
        @Synchronized
        fun close(): IOException? {
            if (closed) return failure
            closed = true
            try {
                val audio = format
                if (failure == null && audio != null && bytes > 0) {
                    val header = ByteBuffer.allocate(HEADER).order(ByteOrder.LITTLE_ENDIAN)
                    header.put("RIFF".toByteArray()).putInt((bytes + HEADER - 8).toInt())
                        .put("WAVE".toByteArray()).put("fmt ".toByteArray()).putInt(16)
                        .putShort(1).putShort(audio.channelCount.toShort()).putInt(audio.sampleRate)
                        .putInt(audio.sampleRate * audio.bytesPerFrame).putShort(audio.bytesPerFrame.toShort())
                        .putShort(16).put("data".toByteArray()).putInt(bytes.toInt())
                    file.seek(0)
                    file.write(header.array())
                    file.fd.sync()
                }
                file.close()
            } catch (e: IOException) {
                failure = failure ?: e
            }
            return failure
        }

        private companion object {
            const val HEADER = 44
        }
    }
}
