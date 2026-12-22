import AVFoundation
import Flutter

/// Lists the voices installed on the device and writes speech to WAV files.
final class Speech {
  private var job: SpeechJob?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/speech", binaryMessenger: messenger)
    channel.setMethodCallHandler(Speech().handle)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "voices":
      let display = Locale(identifier: args?["language"] as? String ?? "en")
      // The first call reads the voices from disk.
      DispatchQueue.global(qos: .userInitiated).async {
        let voices = Self.voices(display)
        DispatchQueue.main.async { result(voices) }
      }
    case "speak":
      guard job == nil, let text = args?["text"] as? String, let id = args?["voice"] as? String,
        let speed = args?["speed"] as? Double, let pitch = args?["pitch"] as? Double,
        let output = args?["output"] as? String
      else { return result(FlutterError(code: "speech", message: nil, details: nil)) }
      guard let voice = AVSpeechSynthesisVoice(identifier: id) else {
        return result(FlutterError(code: "voice", message: nil, details: nil))
      }
      let utterance = AVSpeechUtterance(string: text)
      utterance.voice = voice
      utterance.rate = Self.rate(speed)
      utterance.pitchMultiplier = Float(pitch)
      let next = SpeechJob(URL(fileURLWithPath: output)) { [weak self] code in
        self?.job = nil
        result(code.map { FlutterError(code: $0, message: nil, details: nil) })
      }
      job = next
      next.start(utterance)
    case "progress":
      // The synthesizer does not say how far it is.
      result(nil)
    case "cancel", "release":
      job?.cancel()
      result(nil)
    case "openSettings":
      // iOS has no link to its voice settings.
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// A Personal Voice is only for its owner's private use, and novelty voices
  /// are sound effects.
  private static func voices(_ display: Locale) -> [[String: Any]] {
    AVSpeechSynthesisVoice.speechVoices().filter {
      if #available(iOS 17.0, *) {
        return $0.voiceTraits.isDisjoint(with: [.isPersonalVoice, .isNoveltyVoice])
      }
      return true
    }.map {
      [
        "id": $0.identifier,
        "language": $0.language,
        "languageName": name(of: $0.language, in: display),
        "name": $0.name,
        "quality": $0.quality.rawValue,
      ]
    }
  }

  /// Regions such as 001, the world, say nothing about a voice.
  private static func name(of language: String, in display: Locale) -> String {
    let parts = language.split(separator: "-")
    let plain = parts.count > 1 && Int(parts[1]) != nil ? String(parts[0]) : language
    return display.localizedString(forIdentifier: plain) ?? language
  }

  /// The rate for each speed, measured on iOS 26 from the length of the same
  /// text. The scale is not linear, and 0.5 is normal speech.
  private static let rates: [(speed: Double, rate: Double)] = [
    (0.5, 0), (0.67, 0.15), (0.77, 0.27), (1, 0.5), (1.24, 0.54), (1.43, 0.58), (1.72, 0.62),
    (1.96, 0.66), (2.11, 0.69),
  ]

  private static func rate(_ speed: Double) -> Float {
    guard let above = rates.firstIndex(where: { $0.speed >= speed }) else {
      return Float(rates.last!.rate)
    }
    guard above > 0 else { return Float(rates[0].rate) }
    let (low, high) = (rates[above - 1], rates[above])
    let share = (speed - low.speed) / (high.speed - low.speed)
    return Float(low.rate + share * (high.rate - low.rate))
  }
}

/// Writes one utterance to a 16-bit WAV file. Answers once, on the main queue.
private final class SpeechJob: NSObject, AVSpeechSynthesizerDelegate {
  private let synthesizer = AVSpeechSynthesizer()
  private let output: URL
  private var done: ((String?) -> Void)?
  private let lock = NSLock()
  private var file: AVAudioFile?
  private var closed = false

  init(_ output: URL, done: @escaping (String?) -> Void) {
    self.output = output
    self.done = done
  }

  func start(_ utterance: AVSpeechUtterance) {
    synthesizer.delegate = self
    synthesizer.write(utterance) { [weak self] buffer in self?.add(buffer) }
  }

  func cancel() {
    synthesizer.stopSpeaking(at: .immediate)
    finish("cancelled")
  }

  private func add(_ buffer: AVAudioBuffer) {
    guard let pcm = buffer as? AVAudioPCMBuffer else { return finish("speech") }
    // An empty buffer marks the end.
    if pcm.frameLength == 0 { return finish(nil) }
    lock.lock()
    defer { lock.unlock() }
    guard !closed else { return }
    do {
      if file == nil {
        file = try AVAudioFile(
          forWriting: output,
          settings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: pcm.format.sampleRate,
            AVNumberOfChannelsKey: pcm.format.channelCount, AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
          ],
          commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
      }
      try file?.write(from: pcm)
    } catch {
      let full = (error as NSError).code == NSFileWriteOutOfSpaceError
        || (error as NSError).code == Int(ENOSPC)
      DispatchQueue.main.async { self.finish(full ? "ENOSPC" : "speech") }
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    // Only needed when the empty buffer never comes.
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.finish(nil) }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    finish("cancelled")
  }

  private func finish(_ code: String?) {
    lock.lock()
    closed = true
    // Releasing the file writes its header.
    file = nil
    lock.unlock()
    DispatchQueue.main.async {
      let done = self.done
      self.done = nil
      done?(code)
    }
  }
}
