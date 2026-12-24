package com.ma.toolix

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private var video: VideoProcessor? = null
    private var audio: AudioPreview? = null
    private var images: MethodChannel? = null
    private var network: NetworkInfo? = null
    private var pdf: MethodChannel? = null
    private var pages: PdfPages? = null
    private var clipboard: SecretClipboard? = null
    private var text: MethodChannel? = null
    private var speech: Speech? = null
    private var recorder: SoundRecorder? = null
    private var files: FileOpener? = null
    private var device: DeviceDetails? = null
    private var jsonInbox: JsonInbox? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        video = VideoProcessor(applicationContext, messenger)
        audio = AudioPreview(applicationContext, messenger)
        images = MethodChannel(
            messenger, "com.ma.toolix/images", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply { setMethodCallHandler(ImageCodec(applicationContext)) }
        network = NetworkInfo(this, messenger)
        clipboard = SecretClipboard(applicationContext, messenger)
        pages = PdfPages()
        pdf = MethodChannel(
            messenger, "com.ma.toolix/pdf", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply { setMethodCallHandler(pages) }
        text = MethodChannel(
            messenger, "com.ma.toolix/text", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply { setMethodCallHandler(TextModels(applicationContext)) }
        speech = Speech(applicationContext, messenger)
        recorder = SoundRecorder(this, messenger)
        files = FileOpener(this, messenger)
        device = DeviceDetails(this, messenger)
        jsonInbox = JsonInbox(applicationContext, messenger)
        jsonInbox?.receive(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        jsonInbox?.receive(intent)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (network?.onPermissionResult(requestCode) != true &&
            recorder?.onPermissionResult(requestCode) != true
        ) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        jsonInbox?.dispose()
        jsonInbox = null
        video?.dispose()
        video = null
        audio?.dispose()
        audio = null
        images?.setMethodCallHandler(null)
        images = null
        network?.dispose()
        network = null
        clipboard?.dispose()
        clipboard = null
        pdf?.setMethodCallHandler(null)
        pdf = null
        pages = null
        text?.setMethodCallHandler(null)
        text = null
        speech?.dispose()
        speech = null
        recorder?.dispose()
        recorder = null
        files?.dispose()
        files = null
        device?.dispose()
        device = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
