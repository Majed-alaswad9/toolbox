package com.ma.toolix

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import io.flutter.FlutterInjector
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.FloatBuffer

/**
 * Runs the bundled models that read and hear text. Everything around them is Dart.
 * Runs on the channel's serial background queue. Models stay loaded until
 * "close", because one photo needs a run for every line.
 */
internal class TextModels(private val context: Context) : MethodChannel.MethodCallHandler {
    private val sessions = mutableMapOf<String, OrtSession>()
    private var spoken: Pair<String, SpokenWords>? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "run" -> result.success(run(call))
                "listen" -> result.success(listen(call))
                "close" -> {
                    close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (_: OutOfMemoryError) {
            close()
            result.error("tooLarge", null, null)
        } catch (_: Exception) {
            result.error("io", null, null)
        }
    }

    private fun run(call: MethodCall): Map<String, Any> {
        val session = session(requireNotNull(call.argument<String>("model")))
        val input = requireNotNull(call.argument<FloatArray>("input"))
        val shape = requireNotNull(call.argument<List<Int>>("shape"))
            .map { it.toLong() }.toLongArray()
        require(shape.fold(1L) { size, edge -> size * edge } == input.size.toLong())
        val env = OrtEnvironment.getEnvironment()
        OnnxTensor.createTensor(env, FloatBuffer.wrap(input), shape).use { tensor ->
            session.run(mapOf(session.inputNames.first() to tensor)).use { outputs ->
                val output = outputs[0] as OnnxTensor
                val values = output.floatBuffer
                return mapOf(
                    "values" to FloatArray(values.remaining()).also { values.get(it) },
                    "shape" to output.info.shape.map { it.toInt() }
                )
            }
        }
    }

    private fun listen(call: MethodCall): IntArray {
        val language = requireNotNull(call.argument<String>("language"))
        val samples = requireNotNull(call.argument<FloatArray>("samples"))
        require(language in SpokenWords.LANGUAGES && samples.isNotEmpty())
        val open = spoken?.takeIf { it.first == language } ?: run {
            spoken?.second?.close()
            spoken = null
            (language to SpokenWords(context, language)).also { spoken = it }
        }
        return open.second.recognize(samples)
    }

    private fun session(model: String): OrtSession = sessions.getOrPut(model) {
        require(model in MODELS)
        val key = FlutterInjector.instance().flutterLoader()
            .getLookupKeyForAsset("assets/models/$model.onnx")
        val bytes = context.assets.open(key).use { it.readBytes() }
        OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(Runtime.getRuntime().availableProcessors().coerceIn(1, 4))
            OrtEnvironment.getEnvironment().createSession(bytes, options)
        }
    }

    private fun close() {
        sessions.values.forEach { it.close() }
        sessions.clear()
        spoken?.second?.close()
        spoken = null
    }

    private companion object {
        val MODELS = setOf("ppocrv5_det", "ppocrv5_arabic", "ppocrv5_latin")
    }
}
