import AVFoundation
import Flutter

/// Draws the loudness of a sound file and plays a part of it. Saves nothing.
final class AudioPreview {
  private var levels: AudioLevels?
  private var player: AVPlayer?
  private var status: NSKeyValueObservation?
  private var starting: FlutterResult?
  private var start = 0
  private let reader = DispatchQueue(label: "com.ma.toolix.audio.read", qos: .userInitiated)
  // Taking and returning the audio session can block for a moment.
  private let session = DispatchQueue(label: "com.ma.toolix.audio.session", qos: .userInitiated)

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/audio", binaryMessenger: messenger)
    channel.setMethodCallHandler(AudioPreview().handle)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "waveform":
      guard levels == nil, let path = args?["input"] as? String else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      let job = AudioLevels()
      levels = job
      reader.async {
        let outcome = job.read(Self.asset(path))
        DispatchQueue.main.async {
          self.levels = nil
          switch outcome {
          case .success(let value): result(value)
          case .failure(let code): result(FlutterError(code: code.rawValue, message: nil, details: nil))
          }
        }
      }
    case "progress":
      result(levels?.progress)
    case "cancel":
      levels?.cancel()
      result(nil)
    case "play":
      guard let path = args?["input"] as? String,
        let start = args?["start"] as? Int, let end = args?["end"] as? Int, end > start
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      play(path, start: start, end: end, result: result)
    case "position":
      result(position())
    case "stop":
      stop()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Without precise timing, positions in a variable-bitrate MP3 are guesses.
  private static func asset(_ path: String) -> AVURLAsset {
    AVURLAsset(
      url: URL(fileURLWithPath: path),
      options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
  }

  private func play(_ path: String, start: Int, end: Int, result: @escaping FlutterResult) {
    release("cancelled")
    let item = AVPlayerItem(asset: Self.asset(path))
    item.forwardPlaybackEndTime = CMTime(value: CMTimeValue(end), timescale: 1000)
    let next = AVPlayer()
    player = next
    starting = result
    self.start = start
    session.async {
      // Heard even when the ringer is off, as in other players.
      let audio = AVAudioSession.sharedInstance()
      try? audio.setCategory(.playback)
      try? audio.setActive(true)
      DispatchQueue.main.async {
        guard self.player === next else { return }
        self.status = item.observe(\.status) { [weak self] item, _ in
          DispatchQueue.main.async { self?.ready(next, item) }
        }
        next.replaceCurrentItem(with: item)
      }
    }
  }

  private func ready(_ next: AVPlayer, _ item: AVPlayerItem) {
    guard player === next, starting != nil else { return }
    switch item.status {
    case .readyToPlay:
      status = nil
      let from = CMTime(value: CMTimeValue(start), timescale: 1000)
      next.seek(to: from, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
        DispatchQueue.main.async {
          guard let self, self.player === next else { return }
          next.play()
          self.starting?(nil)
          self.starting = nil
        }
      }
    case .failed:
      stop("unsupported")
    default:
      break
    }
  }

  /// Where the sound is playing in the whole file, or nil once it stopped.
  private func position() -> Int? {
    guard let player else { return nil }
    if starting != nil { return start }
    // The end of the part, and an interruption such as a call, pause the player.
    if player.timeControlStatus == .paused {
      stop()
      return nil
    }
    return Int((player.currentTime().seconds * 1000).rounded())
  }

  private func stop(_ code: String = "cancelled") {
    guard player != nil else { return }
    release(code)
    session.async {
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
  }

  private func release(_ code: String) {
    status = nil
    player?.pause()
    player = nil
    starting?(FlutterError(code: code, message: nil, details: nil))
    starting = nil
  }
}

/// Decodes the first sound track from its beginning and keeps the loudest
/// sample of every 1/20 second, from 0 to 255.
private final class AudioLevels: ReadingJob {
  private static let slots = 20

  func read(_ asset: AVAsset) -> Result<[String: Any], Failure> {
    guard let track = asset.tracks(withMediaType: .audio).first,
      let reader = try? AVAssetReader(asset: asset)
    else { return .failure(.unsupported) }
    let output = AVAssetReaderTrackOutput(
      track: track,
      outputSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ])
    guard reader.canAdd(output) else { return .failure(.unsupported) }
    reader.add(output)
    guard reader.startReading() else { return .failure(.unsupported) }
    let total = track.timeRange.duration.seconds
    var peaks = Data()
    var samples: [Int16] = []
    var rate = 0
    var channels = 0
    var frames = 0
    var peak = 0
    func flush() {
      peaks.append(UInt8(min(255, peak * 255 / 32767)))
      peak = 0
    }
    while let sample = output.copyNextSampleBuffer() {
      if cancelled {
        reader.cancelReading()
        return .failure(.cancelled)
      }
      if rate == 0, let description = CMSampleBufferGetFormatDescription(sample),
        let format = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee
      {
        rate = Int(format.mSampleRate.rounded())
        channels = Int(format.mChannelsPerFrame)
      }
      guard rate > 0, channels > 0, let block = CMSampleBufferGetDataBuffer(sample) else { continue }
      let count = CMBlockBufferGetDataLength(block) / 2
      if samples.count < count { samples = [Int16](repeating: 0, count: count) }
      let status = samples.withUnsafeMutableBytes {
        CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count * 2, destination: $0.baseAddress!)
      }
      guard status == kCMBlockBufferNoErr else {
        reader.cancelReading()
        return .failure(.unsupported)
      }
      samples.withUnsafeBufferPointer { values in
        for frame in 0..<(count / channels) {
          for channel in 0..<channels {
            peak = max(peak, abs(Int(values[frame * channels + channel])))
          }
          frames += 1
          if frames >= (peaks.count + 1) * rate / Self.slots { flush() }
        }
      }
      if total > 0 { report(Double(frames) / Double(rate) / total) }
    }
    if cancelled { return .failure(.cancelled) }
    guard reader.status == .completed, frames > 0 else { return .failure(.unsupported) }
    if frames > peaks.count * rate / Self.slots { flush() }
    return .success([
      "duration": frames * 1000 / rate, "peaks": FlutterStandardTypedData(bytes: peaks),
    ])
  }
}
