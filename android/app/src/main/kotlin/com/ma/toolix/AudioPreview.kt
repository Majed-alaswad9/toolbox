package com.ma.toolix

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.extractor.DefaultExtractorsFactory
import androidx.media3.extractor.mp3.Mp3Extractor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Sources that can start in the middle of any sound file. Without the index,
 * a variable-bitrate MP3 seeks to a guessed time or not at all.
 */
@UnstableApi
internal fun soundSources(context: Context) = DefaultMediaSourceFactory(
    context,
    DefaultExtractorsFactory()
        .setConstantBitrateSeekingEnabled(true)
        .setMp3ExtractorFlags(Mp3Extractor.FLAG_ENABLE_INDEX_SEEKING),
)

internal fun clippedItem(path: String, startMs: Long, endMs: Long): MediaItem = MediaItem.Builder()
    .setUri(Uri.fromFile(File(path)))
    .setClippingConfiguration(
        MediaItem.ClippingConfiguration.Builder()
            .setStartPositionMs(startMs)
            .setEndPositionMs(endMs)
            .build()
    )
    .build()

/** Draws the loudness of a sound file and plays a part of it. Saves nothing. */
@UnstableApi
class AudioPreview(private val context: Context, messenger: BinaryMessenger) {
    private val reader = Executors.newSingleThreadExecutor()
    private val channel = MethodChannel(messenger, "com.ma.toolix/audio")
    private var player: ExoPlayer? = null
    private var starting: MethodChannel.Result? = null
    private var start = 0L

    @Volatile
    private var reading = false

    @Volatile
    private var cancelled = false

    @Volatile
    private var progress = 0.0

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        when (call.method) {
            "waveform" -> {
                if (reading) return reply.error("busy", null, null)
                val path = call.argument<String>("input")!!
                reading = true
                cancelled = false
                progress = 0.0
                reader.execute {
                    val levels = try {
                        waveform(path)
                    } catch (_: Exception) {
                        null
                    }
                    reading = false
                    when {
                        cancelled -> reply.error("cancelled", null, null)
                        levels == null -> reply.error("unsupported", null, null)
                        else -> reply.success(levels)
                    }
                }
            }
            "progress" -> reply.success(if (reading) progress else null)
            "cancel" -> {
                cancelled = true
                reply.success(null)
            }
            "play" -> play(
                call.argument<String>("input")!!,
                call.argument<Number>("start")!!.toLong(),
                call.argument<Number>("end")!!.toLong(),
                reply,
            )
            "position" -> reply.success(position())
            "stop" -> {
                stop()
                reply.success(null)
            }
            else -> reply.notImplemented()
        }
    }

    /** Decodes the first sound track from its beginning and keeps one peak per slot. */
    private fun waveform(path: String): Map<String, Any> {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        try {
            extractor.setDataSource(path)
            val track = (0 until extractor.trackCount).first {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            }
            extractor.selectTrack(track)
            val format = extractor.getTrackFormat(track)
            val total = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) else 0L
            val codec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            decoder = codec
            codec.configure(format, null, null, 0)
            codec.start()
            val meter = PeakMeter()
            val info = MediaCodec.BufferInfo()
            var fed = false
            while (!cancelled) {
                if (!fed) {
                    val index = codec.dequeueInputBuffer(WAIT_US)
                    if (index >= 0) {
                        val size = extractor.readSampleData(codec.getInputBuffer(index)!!, 0)
                        if (size < 0) {
                            codec.queueInputBuffer(index, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            fed = true
                        } else {
                            codec.queueInputBuffer(index, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                val index = codec.dequeueOutputBuffer(info, WAIT_US)
                if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    meter.configure(codec.outputFormat)
                } else if (index >= 0) {
                    if (info.size > 0) {
                        val samples = codec.getOutputBuffer(index)!!
                        samples.position(info.offset)
                        samples.limit(info.offset + info.size)
                        meter.add(samples.order(ByteOrder.nativeOrder()))
                        if (total > 0) progress = (meter.durationUs.toDouble() / total).coerceIn(0.0, 1.0)
                    }
                    codec.releaseOutputBuffer(index, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                }
            }
            return meter.finish()
        } finally {
            decoder?.release()
            extractor.release()
        }
    }

    private fun play(path: String, from: Long, to: Long, reply: MethodChannel.Result) {
        stop()
        starting = reply
        start = from
        val next = ExoPlayer.Builder(context, soundSources(context))
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                    .build(),
                true,
            )
            .setHandleAudioBecomingNoisy(true)
            .build()
        player = next
        next.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) {
                if (player === next && state == Player.STATE_READY) {
                    starting?.success(null)
                    starting = null
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                if (player === next) stop("unsupported")
            }
        })
        next.setMediaItem(clippedItem(path, from, to))
        next.prepare()
        next.play()
    }

    /** Where the sound is playing in the whole file, or null once it stopped. */
    private fun position(): Long? {
        val current = player ?: return null
        if (starting != null) return start
        // Another app taking the sound also pauses the player.
        if (current.playbackState == Player.STATE_ENDED || !current.playWhenReady) {
            stop()
            return null
        }
        return start + current.currentPosition
    }

    private fun stop(error: String = "cancelled") {
        player?.release()
        player = null
        starting?.error(error, null, null)
        starting = null
    }

    fun dispose() {
        cancelled = true
        stop()
        reader.shutdown()
        channel.setMethodCallHandler(null)
    }

    /** The loudest sample of every 1/[SLOTS] second, from 0 to 255. */
    private class PeakMeter {
        private val peaks = ByteArrayOutputStream()
        private var rate = 0
        private var channels = 0
        private var encoding = AudioFormat.ENCODING_PCM_16BIT
        private var frames = 0L
        private var slots = 0L
        private var before = 0L
        private var peak = 0f

        val durationUs get() = before + if (rate > 0) frames * 1_000_000 / rate else 0

        fun configure(format: MediaFormat) {
            before = durationUs
            frames = 0
            slots = 0
            rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            encoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                format.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else AudioFormat.ENCODING_PCM_16BIT
            require(rate > 0 && channels > 0)
        }

        fun add(samples: ByteBuffer) = when (encoding) {
            AudioFormat.ENCODING_PCM_8BIT -> scan(samples, 1) { ((it.get().toInt() and 0xFF) - 128) / 128f }
            AudioFormat.ENCODING_PCM_16BIT -> scan(samples, 2) { it.getShort() / 32768f }
            AudioFormat.ENCODING_PCM_FLOAT -> scan(samples, 4) { it.getFloat() }
            AudioFormat.ENCODING_PCM_24BIT_PACKED -> scan(samples, 3) {
                it.get()
                it.getShort() / 32768f
            }
            AudioFormat.ENCODING_PCM_32BIT -> scan(samples, 4) { it.getInt() / 2147483648f }
            else -> throw IllegalArgumentException()
        }

        private inline fun scan(samples: ByteBuffer, size: Int, read: (ByteBuffer) -> Float) {
            repeat(samples.remaining() / (size * channels)) {
                repeat(channels) { peak = maxOf(peak, abs(read(samples))) }
                frames++
                if (frames >= (slots + 1) * rate / SLOTS) flush()
            }
        }

        private fun flush() {
            peaks.write((peak * 255).roundToInt().coerceIn(0, 255))
            peak = 0f
            slots++
        }

        fun finish(): Map<String, Any> {
            require(durationUs > 0)
            if (frames > slots * rate / SLOTS) flush()
            return mapOf("duration" to durationUs / 1000, "peaks" to peaks.toByteArray())
        }
    }

    private companion object {
        const val SLOTS = 20
        const val WAIT_US = 5_000L
    }
}
