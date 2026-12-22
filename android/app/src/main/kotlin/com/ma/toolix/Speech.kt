package com.ma.toolix

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

/** Lists the voices installed on the device and writes speech to WAV files. */
class Speech(private val context: Context, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "com.ma.toolix/speech")

    /** Null until needed, and again after the tool closes. */
    private var engine: TextToSpeech? = null
    private var ready = false
    private val waiting = mutableListOf<(TextToSpeech?) -> Unit>()

    /** The file being written, by its id. */
    private var job: Pair<String, MethodChannel.Result>? = null
    private var jobs = 0

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        when (call.method) {
            "voices" -> withEngine { reply.success(voices(it, call.argument<String>("language")!!)) }
            "speak" -> speak(call, reply)
            // The engine does not say how far it is.
            "progress" -> reply.success(null)
            "cancel" -> {
                engine?.stop()
                finish("cancelled")
                reply.success(null)
            }
            "release" -> {
                release()
                reply.success(null)
            }
            "openSettings" -> reply.success(openSettings())
            else -> reply.notImplemented()
        }
    }

    /** Calls [use] with null when the device has no working speech engine. */
    private fun withEngine(use: (TextToSpeech?) -> Unit) {
        if (ready) return use(engine)
        waiting += use
        if (engine != null) return
        var created: TextToSpeech? = null
        created = TextToSpeech(context) { status ->
            // It can answer before the constructor returns.
            main.post {
                if (engine !== created) return@post
                ready = status == TextToSpeech.SUCCESS
                if (ready) {
                    created?.setOnUtteranceProgressListener(listener)
                } else {
                    created?.shutdown()
                    engine = null
                }
                val callers = waiting.toList()
                waiting.clear()
                callers.forEach { it(engine) }
            }
        }
        engine = created
    }

    /** Only voices that work without a connection. */
    private fun voices(tts: TextToSpeech?, language: String): List<Map<String, Any?>> {
        val display = Locale.forLanguageTag(language)
        val installed = try {
            tts?.voices
        } catch (_: Exception) {
            null // Some engines fail instead of returning nothing.
        }.orEmpty().filterNotNull().filter {
            !it.isNetworkConnectionRequired &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
        }
        // Google adds a voice such as ar-language that repeats another one.
        val (repeated, own) = installed.partition { it.name.endsWith("-language") }
        val known = own.map { it.locale }.toSet()
        return (own + repeated.filter { it.locale !in known }).map {
            mapOf(
                "id" to it.name,
                "language" to tag(it.locale),
                "languageName" to name(it.locale, display),
                // The engine's names are codes, not something to read.
                "name" to null,
                "quality" to it.quality,
            )
        }
    }

    /** Some engines name languages with three letters, such as ara. */
    private fun tag(locale: Locale): String {
        if (locale.language.length != 3) return locale.toLanguageTag()
        val short = Locale.getISOLanguages().firstOrNull {
            Locale.forLanguageTag(it).isO3Language == locale.language
        }
        return listOf(short ?: locale.language, locale.country)
            .filter { it.isNotEmpty() }
            .joinToString("-")
    }

    /** Regions such as 001 or XA, for any Arabic, say nothing about a voice. */
    private fun name(locale: Locale, display: Locale): String =
        if (locale.country == "XA" || locale.country.toIntOrNull() != null) {
            locale.getDisplayLanguage(display)
        } else locale.getDisplayName(display)

    private fun speak(call: MethodCall, reply: MethodChannel.Result) = withEngine { tts ->
        if (tts == null || job != null) return@withEngine reply.error("speech", null, null)
        val name = call.argument<String>("voice")!!
        val voice = tts.voices.orEmpty().firstOrNull { it.name == name }
        if (voice == null || tts.setVoice(voice) != TextToSpeech.SUCCESS) {
            return@withEngine reply.error("voice", null, null)
        }
        tts.setSpeechRate(call.argument<Number>("speed")!!.toFloat())
        tts.setPitch(call.argument<Number>("pitch")!!.toFloat())
        val id = "toolix-${jobs++}"
        job = id to reply
        val file = File(call.argument<String>("output")!!)
        val status = tts.synthesizeToFile(call.argument<String>("text")!!, Bundle(), file, id)
        if (status != TextToSpeech.SUCCESS) finish("speech", id)
    }

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(id: String?) = Unit
        override fun onDone(id: String?) = post(null, id)

        @Deprecated("Replaced by the version with a code")
        override fun onError(id: String?) = post("speech", id)
        override fun onError(id: String?, code: Int) =
            post(if (code == TextToSpeech.ERROR_NOT_INSTALLED_YET) "voice" else "speech", id)
        override fun onStop(id: String?, interrupted: Boolean) = post("cancelled", id)

        private fun post(error: String?, id: String?) {
            main.post { finish(error, id) }
        }
    }

    /** Answers the running job once. A late event of an older job is ignored. */
    private fun finish(error: String?, id: String? = job?.first) {
        val (running, reply) = job ?: return
        if (running != id) return
        job = null
        if (error == null) reply.success(null) else reply.error(error, null, null)
    }

    private fun openSettings() = try {
        context.startActivity(
            Intent("com.android.settings.TTS_SETTINGS").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        true
    } catch (_: Exception) {
        false
    }

    private fun release() {
        finish("cancelled")
        engine?.shutdown()
        engine = null
        ready = false
        val callers = waiting.toList()
        waiting.clear()
        callers.forEach { it(null) }
    }

    fun dispose() {
        release()
        channel.setMethodCallHandler(null)
    }
}
