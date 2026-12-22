package com.ma.toolix

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import io.flutter.FlutterInjector
import java.nio.FloatBuffer
import java.nio.LongBuffer
import kotlin.math.ceil

/**
 * Runs the bundled Moonshine model of one language. Takes a short piece of
 * 16 kHz mono sound and returns the numbers of its word pieces. Cutting the
 * sound and spelling the words are Dart.
 */
internal class SpokenWords(private val context: Context, private val language: String) : AutoCloseable {
    private val env = OrtEnvironment.getEnvironment()
    private val opened = mutableListOf<AutoCloseable>()
    private val frontend = open("frontend.model")
    private val encoder = open("encoder")
    private val adapter = open("adapter")
    private val cross = open("cross_kv")
    private val decoder = open("decoder_kv")

    // The frontend's weights are the outputs of a model without inputs.
    private val weights = open("frontend.weights").run(emptyMap()).also { opened += it }

    fun recognize(samples: FloatArray): IntArray {
        // The frontend reads whole blocks of 80 ms.
        val sound = samples.copyOf((samples.size + BLOCK - 1) / BLOCK * BLOCK)
        val features = mutableMapOf<String, OnnxTensor>()
        val made = mutableListOf<OnnxTensor>()
        fun floats(values: FloatArray, vararg shape: Long) =
            OnnxTensor.createTensor(env, FloatBuffer.wrap(values), shape).also { made += it }
        fun longs(value: Long, vararg shape: Long) =
            OnnxTensor.createTensor(env, LongBuffer.wrap(longArrayOf(value)), shape).also { made += it }
        try {
            features["audio_chunk"] = floats(sound, 1, sound.size.toLong())
            features["sample_buffer"] = floats(FloatArray(79), 1, 79)
            features["sample_len"] = longs(0, 1)
            features["conv1_buffer"] = floats(FloatArray(WIDTH * 4), 1, WIDTH.toLong(), 4)
            features["conv2_buffer"] = floats(FloatArray(WIDTH * 8), 1, WIDTH * 2L, 4)
            features["frame_count"] = longs(0, 1)
            for ((name, value) in weights) features[name] = value as OnnxTensor
            return frontend.run(features, setOf("features")).use { heard ->
                encoder.run(mapOf("features" to heard.tensor("features"))).use { encoded ->
                    adapter.run(
                        mapOf("encoded" to encoded.tensor("encoded"), "pos_offset" to longs(0, 1))
                    ).use { memory ->
                        cross.run(mapOf("memory" to memory.tensor("memory"))).use { keys ->
                            decode(keys, memory.tensor("memory").info.shape[1])
                        }
                    }
                }
            }
        } finally {
            made.forEach { it.close() }
        }
    }

    /** Picks the likeliest word piece until the model says that it is done. */
    private fun decode(keys: OrtSession.Result, frames: Long): IntArray {
        // Speech is never faster than this. Without a limit the model can
        // repeat itself forever on a short or noisy piece.
        val limit = ceil(frames * .02 * 6.5).toInt()
        val words = mutableListOf<Int>()
        val empty = FloatArray(0)
        val shape = longArrayOf(LAYERS, 1, HEADS, 0, WIDTH / HEADS)
        val start = List(2) { OnnxTensor.createTensor(env, FloatBuffer.wrap(empty), shape) }
        var past: OrtSession.Result? = null
        var word = BEGIN
        try {
            repeat(limit) {
                val next = OnnxTensor.createTensor(
                    env, LongBuffer.wrap(longArrayOf(word.toLong())), longArrayOf(1, 1)
                ).use { token ->
                    decoder.run(
                        mapOf(
                            "token" to token,
                            "k_self" to (past?.tensor("out_k_self") ?: start[0]),
                            "v_self" to (past?.tensor("out_v_self") ?: start[1]),
                            "out_k_cross" to keys.tensor("k_cross"),
                            "out_v_cross" to keys.tensor("v_cross"),
                        ),
                        setOf("logits", "out_k_self", "out_v_self"),
                    )
                }
                past?.close()
                past = next
                word = likeliest(next.tensor("logits").floatBuffer)
                if (word == END) return words.toIntArray()
                words += word
            }
            return words.toIntArray()
        } finally {
            past?.close()
            start.forEach { it.close() }
        }
    }

    private fun likeliest(scores: FloatBuffer): Int {
        var best = 0
        for (i in 1 until scores.remaining()) if (scores[i] > scores[best]) best = i
        return best
    }

    private fun OrtSession.Result.tensor(name: String) = get(name).get() as OnnxTensor

    private fun open(part: String): OrtSession {
        val key = FlutterInjector.instance().flutterLoader()
            .getLookupKeyForAsset("assets/models/moonshine_${language}_$part.ort")
        val bytes = context.assets.open(key).use { it.readBytes() }
        return OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(Runtime.getRuntime().availableProcessors().coerceIn(1, 4))
            env.createSession(bytes, options)
        }.also { opened += it }
    }

    override fun close() = opened.asReversed().forEach { it.close() }

    companion object {
        val LANGUAGES = setOf("ar", "en")
        private const val BLOCK = 1280
        private const val WIDTH = 320
        private const val LAYERS = 6L
        private const val HEADS = 8L
        private const val BEGIN = 1
        private const val END = 2
    }
}
