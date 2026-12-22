package com.ma.toolix

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.system.ErrnoException
import android.system.OsConstants
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread
import kotlin.math.abs

/**
 * Records speech from the microphone to a 16 kHz mono WAV file, only while
 * the page asks for it.
 */
internal class SoundRecorder(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.ma.toolix/recorder")
    private val main = Handler(Looper.getMainLooper())
    private var job: Job? = null

    /** The output path and answer that wait for the permission dialog. */
    private var asking: Pair<String, MethodChannel.Result>? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                val output = call.argument<String>("output")!!
                if (job != null || asking != null) return reply.error("busy", null, null)
                if (allowed()) return start(output, reply)
                asking = output to reply
                activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST)
            }
            "status" -> reply.success(
                job?.takeIf { it.running }?.let { mapOf("time" to it.time, "level" to it.takeLevel()) }
            )
            "stop" -> {
                val current = job ?: return reply.error("record", null, null)
                job = null
                keepScreenOn(false)
                // Waits for the last samples and the header.
                thread {
                    val failure = current.finish()
                    main.post {
                        if (failure == null) reply.success(current.time) else reply.error(failure, null, null)
                    }
                }
            }
            "openSettings" -> {
                activity.startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", activity.packageName, null),
                    )
                )
                reply.success(null)
            }
            else -> reply.notImplemented()
        }
    }

    private fun allowed() = activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
        PackageManager.PERMISSION_GRANTED

    /** Forwarded from the activity. */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        val (output, reply) = asking ?: return true
        asking = null
        when {
            allowed() -> start(output, reply)
            // After a second refusal Android stops showing the dialog.
            !activity.shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO) ->
                reply.error("blocked", null, null)
            else -> reply.error("denied", null, null)
        }
        return true
    }

    private fun start(output: String, reply: MethodChannel.Result) {
        try {
            job = Job(File(output))
            // A dark screen hides the app, which ends the recording.
            keepScreenOn(true)
            reply.success(null)
        } catch (_: Exception) {
            reply.error("record", null, null)
        }
    }

    private fun keepScreenOn(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        activity.window.run { if (on) addFlags(flag) else clearFlags(flag) }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        asking?.second?.error("cancelled", null, null)
        asking = null
        job?.let {
            keepScreenOn(false)
            thread { it.finish() }
        }
        job = null
    }

    private class Job(output: File) {
        private val record = open()
        private val file: RandomAccessFile

        @Volatile
        var running = true
            private set

        @Volatile
        private var frames = 0L

        @Volatile
        private var peak = 0

        @Volatile
        private var failure: String? = null
        private val writer: Thread

        val time get() = frames * 1000 / RATE

        init {
            try {
                file = RandomAccessFile(output, "rw")
                file.setLength(0)
                file.write(ByteArray(HEADER))
                record.startRecording()
                check(record.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            } catch (error: Exception) {
                record.release()
                throw error
            }
            writer = thread(name = "toolix-recorder") { write() }
        }

        /** The loudest sample since the last call, from 0 to 1. */
        fun takeLevel(): Double = (peak / 32768.0).also { peak = 0 }

        private fun write() {
            val samples = ShortArray(RATE / 10)
            val bytes = ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN)
            try {
                while (running) {
                    val count = record.read(samples, 0, samples.size)
                    if (count <= 0) {
                        // Stopping also ends a read early.
                        if (running) failure = "record"
                        break
                    }
                    var loudest = peak
                    for (i in 0 until count) loudest = maxOf(loudest, abs(samples[i].toInt()))
                    bytes.clear()
                    bytes.asShortBuffer().put(samples, 0, count)
                    file.write(bytes.array(), 0, count * 2)
                    frames += count
                    peak = loudest
                }
            } catch (error: IOException) {
                failure = if ((error.cause as? ErrnoException)?.errno == OsConstants.ENOSPC) "ENOSPC" else "record"
            }
            running = false
        }

        /** Returns what went wrong, or null. What was heard before is kept. */
        fun finish(): String? {
            running = false
            writer.join()
            try {
                record.stop()
            } catch (_: IllegalStateException) {
                // It had already stopped.
            }
            record.release()
            return try {
                file.use {
                    it.seek(0)
                    it.write(header(frames.toInt() * 2))
                }
                if (frames == 0L) failure ?: "record" else failure.takeIf { it == "ENOSPC" }
            } catch (_: IOException) {
                "record"
            }
        }

        @SuppressLint("MissingPermission")
        private fun open(): AudioRecord {
            val smallest = AudioRecord.getMinBufferSize(
                RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT
            )
            val record = AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT, maxOf(smallest, RATE * 2)
            )
            if (record.state != AudioRecord.STATE_INITIALIZED) {
                record.release()
                throw IllegalStateException()
            }
            return record
        }

        private fun header(size: Int) = ByteBuffer.allocate(HEADER).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RIFF".toByteArray()).putInt(36 + size).put("WAVE".toByteArray())
            put("fmt ".toByteArray()).putInt(16).putShort(1).putShort(1)
            putInt(RATE).putInt(RATE * 2).putShort(2).putShort(16)
            put("data".toByteArray()).putInt(size)
        }.array()
    }

    private companion object {
        const val REQUEST = 4218
        const val RATE = 16000
        const val HEADER = 44
    }
}
