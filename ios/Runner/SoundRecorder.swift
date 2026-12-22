import AVFoundation
import Flutter
import UIKit

/// Records speech from the microphone to a 16 kHz mono WAV file, only while
/// the page asks for it.
final class SoundRecorder: NSObject, AVAudioRecorderDelegate {
  private var recorder: AVAudioRecorder?
  private var asking = false
  private var time = 0
  private var stopped = false
  // Taking and returning the audio session can block for a moment.
  private let session = DispatchQueue(label: "com.ma.toolix.recorder", qos: .userInitiated)

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/recorder", binaryMessenger: messenger)
    let recorder = SoundRecorder()
    NotificationCenter.default.addObserver(
      recorder, selector: #selector(interrupted), name: AVAudioSession.interruptionNotification,
      object: nil)
    channel.setMethodCallHandler(recorder.handle)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "start":
      guard recorder == nil, !asking,
        let output = (call.arguments as? [String: Any])?["output"] as? String
      else { return result(Self.error("busy")) }
      let audio = AVAudioSession.sharedInstance()
      // iOS asks only once. After that, only its settings can change it.
      if audio.recordPermission == .denied { return result(Self.error("blocked")) }
      asking = true
      audio.requestRecordPermission { allowed in
        guard allowed else {
          return DispatchQueue.main.async {
            self.asking = false
            result(Self.error("denied"))
          }
        }
        self.session.async { self.start(URL(fileURLWithPath: output), result) }
      }
    case "status":
      guard let recorder, !stopped, recorder.isRecording else { return result(nil) }
      time = Int(recorder.currentTime * 1000)
      recorder.updateMeters()
      result(["time": time, "level": pow(10, Double(recorder.peakPower(forChannel: 0)) / 20)])
    case "stop":
      guard let current = recorder else { return result(Self.error("record")) }
      if current.isRecording { time = Int(current.currentTime * 1000) }
      let length = time
      recorder = nil
      UIApplication.shared.isIdleTimerDisabled = false
      session.async {
        current.stop()
        try? AVAudioSession.sharedInstance().setActive(
          false, options: .notifyOthersOnDeactivation)
        DispatchQueue.main.async { result(length > 0 ? length : Self.error("record")) }
      }
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func start(_ output: URL, _ result: @escaping FlutterResult) {
    var next: AVAudioRecorder?
    do {
      let audio = AVAudioSession.sharedInstance()
      try audio.setCategory(.record)
      try audio.setActive(true)
      let recorder = try AVAudioRecorder(
        url: output,
        settings: [
          AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
          AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
          AVLinearPCMIsBigEndianKey: false,
        ])
      recorder.isMeteringEnabled = true
      if recorder.record() { next = recorder }
    } catch {}
    DispatchQueue.main.async {
      self.asking = false
      self.stopped = false
      self.time = 0
      self.recorder = next
      next?.delegate = self
      // A dark screen hides the app, which ends the recording.
      UIApplication.shared.isIdleTimerDisabled = next != nil
      result(next == nil ? Self.error("record") : nil)
    }
  }

  /// A call took the microphone. What was heard before is kept.
  @objc private func interrupted(_ notification: Notification) {
    let kind = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
    guard kind == AVAudioSession.InterruptionType.began.rawValue else { return }
    DispatchQueue.main.async { self.stopped = true }
  }

  func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
    DispatchQueue.main.async { self.stopped = true }
  }

  private static func error(_ code: String) -> FlutterError {
    FlutterError(code: code, message: nil, details: nil)
  }
}
