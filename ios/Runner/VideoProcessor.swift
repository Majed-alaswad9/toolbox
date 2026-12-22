import AVFoundation
import Flutter

final class VideoProcessor {
  private static let outputs: [String: AVFileType] = ["mp4": .mp4, "mov": .mov, "m4v": .m4v]
  private var active: AVAssetExportSession?
  private var preparing = false
  private var merging: UUID?
  private var job: ReadingJob?
  private let reader = DispatchQueue(label: "com.ma.toolix.video.read", qos: .userInitiated)
  private let gifReader = DispatchQueue(label: "com.ma.toolix.video.gif", qos: .userInitiated)

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/video", binaryMessenger: messenger)
    channel.setMethodCallHandler(VideoProcessor().handle)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "progress":
      result(active.map { Double($0.progress) } ?? job?.progress)
    case "cancel":
      if preparing { active = nil }
      merging = nil
      active?.cancelExport()
      job?.cancel()
      result(nil)
    case "merge":
      guard active == nil, job == nil, merging == nil, let args = call.arguments as? [String: Any],
        let paths = args["inputs"] as? [String], paths.count >= 2,
        let output = args["output"] as? String,
        let width = args["width"] as? Int, let height = args["height"] as? Int, width > 0, height > 0
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      let token = UUID()
      merging = token
      let audio = args["audio"] as? Bool == true
      reader.async {
        let built = Self.merge(
          paths.map { AVURLAsset(url: URL(fileURLWithPath: $0)) },
          size: CGSize(width: width, height: height), audio: audio)
        DispatchQueue.main.async {
          guard self.merging == token else {
            return result(FlutterError(code: "cancelled", message: nil, details: nil))
          }
          self.merging = nil
          guard let built,
            let session = AVAssetExportSession(asset: built.asset, presetName: AVAssetExportPresetHighestQuality),
            session.supportedFileTypes.contains(.mp4)
          else {
            return result(FlutterError(code: "unsupported", message: nil, details: nil))
          }
          let url = URL(fileURLWithPath: output)
          session.videoComposition = built.video
          session.outputURL = url
          session.outputFileType = .mp4
          self.active = session
          self.export(session, asset: built.asset, url: url, result: result)
        }
      }
    case "details":
      guard let path = (call.arguments as? [String: Any])?["input"] as? String else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      reader.async {
        let details = Self.details(AVURLAsset(url: URL(fileURLWithPath: path)))
        DispatchQueue.main.async {
          result(details ?? FlutterError(code: "unsupported", message: nil, details: nil))
        }
      }
    case "audioInfo":
      guard let path = (call.arguments as? [String: Any])?["input"] as? String else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      reader.async {
        let info = Self.audioInfo(AVURLAsset(url: URL(fileURLWithPath: path)))
        DispatchQueue.main.async { result(info) }
      }
    case "audio":
      guard active == nil, job == nil, let args = call.arguments as? [String: Any],
        let path = args["input"] as? String, let output = args["output"] as? String
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      // The length of a raw AAC or variable-bitrate MP3 is otherwise a guess.
      let asset = AVURLAsset(
        url: URL(fileURLWithPath: path),
        options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
      guard let track = asset.tracks(withMediaType: .audio).first,
        let range = Self.range(args, of: track)
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      if args["format"] as? String == "wav" {
        guard let target = args["wav"] as? String else {
          return result(FlutterError(code: "unsupported", message: nil, details: nil))
        }
        let wav = WavAudio()
        start(wav, result: result) { wav.read(asset: asset, range: range, to: target) }
        return
      }
      // The export presets have one quality, so a chosen bitrate needs a writer.
      if let bitrate = args["bitrate"] as? Int {
        let aac = AacAudio()
        start(aac, result: result) {
          aac.encode(asset: asset, track: track, range: range, bitrate: bitrate, to: output)
        }
        return
      }
      // Only the first sound track goes into the M4A. AAC is copied as it is.
      let composition = AVMutableComposition()
      guard let added = composition.addMutableTrack(
          withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
        (try? added.insertTimeRange(range, of: track, at: .zero)) != nil
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      let presets = args["aac"] as? Bool == true
        ? [AVAssetExportPresetPassthrough, AVAssetExportPresetAppleM4A] : [AVAssetExportPresetAppleM4A]
      guard let session = presets.lazy
        .compactMap({ AVAssetExportSession(asset: composition, presetName: $0) })
        .first(where: { $0.supportedFileTypes.contains(.m4a) })
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      active = session
      let url = URL(fileURLWithPath: output)
      session.outputURL = url
      session.outputFileType = .m4a
      export(session, asset: asset, url: url, audioOnly: true, result: result)
    case "gif":
      guard active == nil, job == nil, let args = call.arguments as? [String: Any],
        let path = args["input"] as? String, let target = args["frames"] as? String,
        let start = args["start"] as? Int, let end = args["end"] as? Int, end > start,
        let rate = args["rate"] as? Int, rate > 0,
        let width = args["width"] as? Int, let height = args["height"] as? Int
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      let gif = GifFrames()
      job = gif
      gifReader.async {
        let outcome = gif.read(
          asset: AVURLAsset(url: URL(fileURLWithPath: path)), args: args, to: target,
          range: CMTimeRange(
            start: CMTime(value: CMTimeValue(start), timescale: 1000),
            end: CMTime(value: CMTimeValue(end), timescale: 1000)),
          rate: Int32(rate), width: width, height: height)
        DispatchQueue.main.async {
          self.job = nil
          switch outcome {
          case .success(let times): result(["timestamps": times])
          case .failure(let code): result(FlutterError(code: code.rawValue, message: nil, details: nil))
          }
        }
      }
    case "inspect", "conversionInfo":
      guard let path = (call.arguments as? [String: String])?["input"] else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      reader.async {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        guard let track = asset.tracks(withMediaType: .video).first else {
          DispatchQueue.main.async { result(FlutterError(code: "unsupported", message: nil, details: nil)) }
          return
        }
        let size = Self.bounds(track).size
        var info: [String: Any] = [
          "width": Int(size.width.rounded()), "height": Int(size.height.rounded()),
          "duration": asset.duration.isNumeric ? Int((asset.duration.seconds * 1000).rounded()) : 0,
        ]
        if call.method == "conversionInfo" {
          let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality)
          let types = session?.supportedFileTypes ?? []
          info["formats"] = Self.outputs.filter { types.contains($0.value) }.keys.sorted()
          info["audio"] = !asset.tracks(withMediaType: .audio).isEmpty
        }
        DispatchQueue.main.async { [info] in result(info) }
      }
    case "compress", "resize", "convert":
      guard active == nil, let args = call.arguments as? [String: Any],
        let path = args["input"] as? String, let output = args["output"] as? String
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      let asset = AVURLAsset(url: URL(fileURLWithPath: path))
      let preset = call.method != "compress" ? AVAssetExportPresetHighestQuality : [
        "small": AVAssetExportPresetLowQuality,
        "balanced": AVAssetExportPresetMediumQuality,
        "clear": AVAssetExportPreset1280x720,
      ][args["quality"] as? String ?? ""]
      guard let preset, let session = AVAssetExportSession(asset: asset, presetName: preset) else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      guard let type = Self.outputs[args["format"] as? String ?? "mp4"],
        session.supportedFileTypes.contains(type)
      else {
        return result(FlutterError(code: "unsupported", message: nil, details: nil))
      }
      active = session
      let url = URL(fileURLWithPath: output)
      session.outputURL = url
      session.outputFileType = type
      if call.method == "resize" {
        preparing = true
        reader.async {
          let composition = Self.composition(asset, args: args)
          DispatchQueue.main.async {
            self.preparing = false
            guard self.active === session, let composition else {
              if self.active === session { self.active = nil }
              return result(FlutterError(code: "unsupported", message: nil, details: nil))
            }
            session.videoComposition = composition
            self.export(session, asset: asset, url: url, result: result)
          }
        }
      } else {
        export(session, asset: asset, url: url, result: result)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The part of a sound track to save: all of it unless the call has times.
  private static func range(_ args: [String: Any], of track: AVAssetTrack) -> CMTimeRange? {
    guard let end = args["end"] as? Int else { return track.timeRange }
    guard let start = args["start"] as? Int, end > start else { return nil }
    let part = CMTimeRange(
      start: CMTime(value: CMTimeValue(start), timescale: 1000),
      end: CMTime(value: CMTimeValue(end), timescale: 1000)
    ).intersection(track.timeRange)
    return part.duration.seconds > 0 ? part : nil
  }

  private static func bounds(_ track: AVAssetTrack) -> CGRect {
    CGRect(origin: .zero, size: track.naturalSize).applying(track.preferredTransform).standardized
  }

  fileprivate static func composition(_ asset: AVAsset, args: [String: Any], rate: Int32? = nil) -> AVVideoComposition? {
    guard let track = asset.tracks(withMediaType: .video).first,
      let width = args["width"] as? Int, let height = args["height"] as? Int
    else { return nil }
    let frame = bounds(track)
    guard frame.width > 0, frame.height > 0 else { return nil }
    let size = CGSize(width: width, height: height)
    // Normalize the rotated frame's origin before scaling in display coordinates.
    let transform = track.preferredTransform
      .concatenating(CGAffineTransform(translationX: -frame.minX, y: -frame.minY))
      .concatenating(CGAffineTransform(scaleX: size.width / frame.width, y: size.height / frame.height))
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
    layer.setTransform(transform, at: .zero)
    let instruction = AVMutableVideoCompositionInstruction()
    instruction.timeRange = CMTimeRange(start: .zero, duration: asset.duration)
    instruction.layerInstructions = [layer]
    let composition = AVMutableVideoComposition()
    composition.instructions = [instruction]
    composition.renderSize = size
    let fps = Double(track.nominalFrameRate)
    composition.frameDuration = rate.map { CMTime(value: 1, timescale: $0) }
      ?? CMTime(seconds: fps > 0 ? 1 / fps : 1 / 30, preferredTimescale: 60000)
    return composition
  }

  /// One video and one sound track with the inputs end to end. Each picture
  /// is turned upright, scaled to fit [size] and centred on black.
  private static func merge(_ assets: [AVAsset], size: CGSize, audio: Bool)
    -> (asset: AVAsset, video: AVVideoComposition)?
  {
    let composition = AVMutableComposition()
    guard let video = composition.addMutableTrack(
      withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { return nil }
    let sound = audio
      ? composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
      : nil
    if audio, sound == nil { return nil }
    var instructions: [AVVideoCompositionInstructionProtocol] = []
    var cursor = CMTime.zero
    var rate: Float = 0
    for asset in assets {
      guard let track = asset.tracks(withMediaType: .video).first else { return nil }
      let range = track.timeRange
      guard range.duration.seconds > 0,
        (try? video.insertTimeRange(range, of: track, at: cursor)) != nil
      else { return nil }
      if let sound {
        if let source = asset.tracks(withMediaType: .audio).first {
          // Sound never runs past its own picture.
          let part = source.timeRange.intersection(range)
          if part.duration.seconds > 0 {
            guard (try? sound.insertTimeRange(part, of: source, at: cursor + part.start - range.start)) != nil
            else { return nil }
          }
        }
      }
      let frame = bounds(track)
      guard frame.width > 0, frame.height > 0 else { return nil }
      let scale = min(size.width / frame.width, size.height / frame.height)
      let transform = track.preferredTransform
        .concatenating(CGAffineTransform(translationX: -frame.minX, y: -frame.minY))
        .concatenating(CGAffineTransform(scaleX: scale, y: scale))
        .concatenating(CGAffineTransform(
          translationX: (size.width - frame.width * scale) / 2,
          y: (size.height - frame.height * scale) / 2))
      // One instruction per video keeps each transform to its own time.
      let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: video)
      layer.setTransform(transform, at: cursor)
      let instruction = AVMutableVideoCompositionInstruction()
      instruction.timeRange = CMTimeRange(start: cursor, duration: range.duration)
      instruction.layerInstructions = [layer]
      instructions.append(instruction)
      rate = max(rate, track.nominalFrameRate)
      cursor = cursor + range.duration
    }
    let output = AVMutableVideoComposition()
    output.instructions = instructions
    output.renderSize = size
    let fps = Double(min(rate, 60))
    output.frameDuration = CMTime(seconds: fps > 0 ? 1 / fps : 1 / 30, preferredTimescale: 60000)
    return (composition, output)
  }

  /// The first picture and sound tracks: display size, length, codecs as
  /// four-character codes, the average frame rate and whether it is HDR.
  private static func details(_ asset: AVAsset) -> [String: Any]? {
    guard let track = asset.tracks(withMediaType: .video).first,
      let description = track.formatDescriptions.first
    else { return nil }
    let frame = bounds(track)
    let seconds = asset.duration.seconds
    guard frame.width > 0, frame.height > 0, seconds.isFinite, seconds > 0 else { return nil }
    var info: [String: Any] = [
      "width": Int(frame.width.rounded()),
      "height": Int(frame.height.rounded()),
      "duration": Int((seconds * 1000).rounded()),
      "codec": fourCC(CMFormatDescriptionGetMediaSubType(description as! CMFormatDescription)),
      "hdr": track.hasMediaCharacteristic(.containsHDRVideo),
    ]
    if track.nominalFrameRate > 0 { info["frameRate"] = Double(track.nominalFrameRate) }
    if let audio = asset.tracks(withMediaType: .audio).first,
      let sound = audio.formatDescriptions.first,
      let format = CMAudioFormatDescriptionGetStreamBasicDescription(
        sound as! CMAudioFormatDescription)?.pointee
    {
      info["audioCodec"] = fourCC(format.mFormatID)
      info["sampleRate"] = Int(format.mSampleRate.rounded())
      info["channels"] = Int(format.mChannelsPerFrame)
    }
    return info
  }

  private static func fourCC(_ code: FourCharCode) -> String {
    let bytes = [24, 16, 8, 0].map { UInt8((code >> $0) & 0xFF) }
    return String(bytes: bytes, encoding: .macOSRoman) ?? String(code)
  }

  private func start(
    _ job: ReadingJob, result: @escaping FlutterResult,
    work: @escaping () -> Result<Void, ReadingJob.Failure>
  ) {
    self.job = job
    gifReader.async {
      let outcome = work()
      DispatchQueue.main.async {
        self.job = nil
        switch outcome {
        case .success: result(nil)
        case .failure(let code): result(FlutterError(code: code.rawValue, message: nil, details: nil))
        }
      }
    }
  }

  private static func audioInfo(_ asset: AVAsset) -> [String: Any] {
    let audio = asset.tracks(withMediaType: .audio).first
    var info: [String: Any] = ["audio": audio != nil, "video": !asset.tracks(withMediaType: .video).isEmpty]
    if let audio, let description = audio.formatDescriptions.first,
      let format = CMAudioFormatDescriptionGetStreamBasicDescription(
        description as! CMAudioFormatDescription)?.pointee
    {
      info["aac"] = format.mFormatID == kAudioFormatMPEG4AAC
      info["rate"] = Int(format.mSampleRate.rounded())
      info["channels"] = Int(format.mChannelsPerFrame)
      let seconds = audio.timeRange.duration.seconds
      info["duration"] = seconds.isFinite ? Int((seconds * 1000).rounded()) : 0
    }
    return info
  }

  private func export(
    _ session: AVAssetExportSession, asset: AVAsset, url: URL, audioOnly: Bool = false,
    result: @escaping FlutterResult
  ) {
    session.exportAsynchronously {
      let copy = AVURLAsset(url: url)
      let valid = session.status == .completed
        && copy.tracks(withMediaType: .video).isEmpty == audioOnly
        && copy.duration.seconds > 0
        && (asset.tracks(withMediaType: .audio).isEmpty || !copy.tracks(withMediaType: .audio).isEmpty)
      let code = (session.error as NSError?)?.code == AVError.diskFull.rawValue
        ? "ENOSPC" : "unsupported"
      DispatchQueue.main.async {
        self.active = nil
        result(valid ? nil : FlutterError(code: code, message: nil, details: nil))
      }
    }
  }
}

/// A native read that Dart polls for progress and may cancel.
class ReadingJob {
  enum Failure: String, Error { case unsupported, cancelled, full = "ENOSPC" }

  private let lock = NSLock()
  private var fraction = 0.0
  private var stopped = false

  var progress: Double {
    lock.lock()
    defer { lock.unlock() }
    return fraction
  }

  func cancel() {
    lock.lock()
    stopped = true
    lock.unlock()
  }

  var cancelled: Bool {
    lock.lock()
    defer { lock.unlock() }
    return stopped
  }

  func report(_ value: Double) {
    lock.lock()
    fraction = min(1, max(0, value))
    lock.unlock()
  }

  static func full(_ error: Error) -> Bool {
    let error = error as NSError
    return (error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError)
      || (error.domain == NSPOSIXErrorDomain && error.code == Int(ENOSPC))
      || (error.domain == AVFoundationErrorDomain && error.code == AVError.diskFull.rawValue)
  }
}

/// Reads upright, scaled frames at a fixed rate and writes packed, top-down
/// RGB rows for the Dart GIF encoder, with each frame's time in milliseconds.
private final class GifFrames: ReadingJob {

  func read(
    asset: AVAsset, args: [String: Any], to path: String, range: CMTimeRange,
    rate: Int32, width: Int, height: Int
  ) -> Result<[Int], Failure> {
    guard let track = asset.tracks(withMediaType: .video).first,
      let composition = VideoProcessor.composition(asset, args: args, rate: rate),
      let reader = try? AVAssetReader(asset: asset)
    else { return .failure(.unsupported) }
    reader.timeRange = range
    let output = AVAssetReaderVideoCompositionOutput(
      videoTracks: [track],
      videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    output.videoComposition = composition
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { return .failure(.unsupported) }
    reader.add(output)
    guard FileManager.default.createFile(atPath: path, contents: nil),
      let file = FileHandle(forWritingAtPath: path)
    else { return .failure(.unsupported) }
    defer { try? file.close() }
    guard reader.startReading() else { return .failure(.unsupported) }
    var times: [Int] = []
    var frame = Data(count: width * height * 3)
    while let sample = output.copyNextSampleBuffer() {
      if cancelled {
        reader.cancelReading()
        return .failure(.cancelled)
      }
      guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
      guard CVPixelBufferGetWidth(buffer) == width, CVPixelBufferGetHeight(buffer) == height else {
        reader.cancelReading()
        return .failure(.unsupported)
      }
      CVPixelBufferLockBaseAddress(buffer, .readOnly)
      if let base = CVPixelBufferGetBaseAddress(buffer) {
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        frame.withUnsafeMutableBytes { (rgb: UnsafeMutableRawBufferPointer) in
          let source = base.assumingMemoryBound(to: UInt8.self)
          for y in 0..<height {
            let row = source + y * stride
            for x in 0..<width {
              let to = (y * width + x) * 3
              rgb[to] = row[x * 4 + 2]
              rgb[to + 1] = row[x * 4 + 1]
              rgb[to + 2] = row[x * 4]
            }
          }
        }
      }
      CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
      do {
        try file.write(contentsOf: frame)
      } catch {
        reader.cancelReading()
        return .failure(Self.full(error) ? .full : .unsupported)
      }
      let time = CMSampleBufferGetPresentationTimeStamp(sample)
      times.append(Int((time.seconds * 1000).rounded()))
      report((time - range.start).seconds / range.duration.seconds)
    }
    if cancelled { return .failure(.cancelled) }
    guard reader.status == .completed, !times.isEmpty else {
      return .failure(reader.error.map(Self.full) == true ? .full : .unsupported)
    }
    do {
      try file.synchronize()
    } catch {
      return .failure(Self.full(error) ? .full : .unsupported)
    }
    return .success(times)
  }

}

/// Decodes part of the first sound track to 16-bit little-endian PCM and
/// writes it as a WAV file at the source rate and channel count.
private final class WavAudio: ReadingJob {
  func read(asset: AVAsset, range: CMTimeRange, to path: String) -> Result<Void, Failure> {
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
    reader.timeRange = range
    guard FileManager.default.createFile(atPath: path, contents: nil),
      let file = FileHandle(forWritingAtPath: path)
    else { return .failure(.unsupported) }
    defer { try? file.close() }
    var rate = 0
    var channels = 0
    var bytes = 0
    var limit = Int.max
    do {
      try file.write(contentsOf: Data(count: 44))
      guard reader.startReading() else { return .failure(.unsupported) }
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
          // The reader sometimes adds the MP3 decoder's delay, 529 frames of
          // silence, after the range. It would be a gap between merged files.
          let frames = (range.duration.seconds * Double(rate)).rounded()
          if frames.isFinite { limit = Int(frames) * channels * 2 }
        }
        guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
        let length = min(CMBlockBufferGetDataLength(block), limit - bytes)
        if length <= 0 { continue }
        var data = Data(count: length)
        let status = data.withUnsafeMutableBytes {
          CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: $0.baseAddress!)
        }
        guard status == kCMBlockBufferNoErr else {
          reader.cancelReading()
          return .failure(.unsupported)
        }
        try file.write(contentsOf: data)
        bytes += length
        let time = CMSampleBufferGetPresentationTimeStamp(sample)
        report((time - range.start).seconds / range.duration.seconds)
      }
      if cancelled { return .failure(.cancelled) }
      guard reader.status == .completed, bytes > 0, rate > 0, channels > 0 else {
        return .failure(reader.error.map(Self.full) == true ? .full : .unsupported)
      }
      var header = Data()
      func put<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { header.append(contentsOf: $0) } }
      header.append(contentsOf: Array("RIFF".utf8))
      put(UInt32(bytes + 36))
      header.append(contentsOf: Array("WAVEfmt ".utf8))
      put(UInt32(16))
      put(UInt16(1))
      put(UInt16(channels))
      put(UInt32(rate))
      put(UInt32(rate * channels * 2))
      put(UInt16(channels * 2))
      put(UInt16(16))
      header.append(contentsOf: Array("data".utf8))
      put(UInt32(bytes))
      try file.seek(toOffset: 0)
      try file.write(contentsOf: header)
      try file.synchronize()
      return .success(())
    } catch {
      reader.cancelReading()
      return .failure(Self.full(error) ? .full : .unsupported)
    }
  }
}

/// Encodes one sound track as AAC in an M4A file at a chosen bitrate.
private final class AacAudio: ReadingJob {
  private static let rates = [8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000]

  func encode(
    asset: AVAsset, track: AVAssetTrack, range: CMTimeRange, bitrate: Int, to path: String
  ) -> Result<Void, Failure> {
    guard let description = track.formatDescriptions.first,
      let format = CMAudioFormatDescriptionGetStreamBasicDescription(
        description as! CMAudioFormatDescription)?.pointee,
      let reader = try? AVAssetReader(asset: asset),
      let writer = try? AVAssetWriter(outputURL: URL(fileURLWithPath: path), fileType: .m4a)
    else { return .failure(.unsupported) }
    let channels = Int(format.mChannelsPerFrame)
    let source = Int(format.mSampleRate.rounded())
    // AAC allows only these rates, and the encoder stops at 48 kHz.
    let rate = Self.rates.first { $0 >= source } ?? 48000
    guard let allowed = Self.bitrate(bitrate, rate: rate, channels: channels) else {
      return .failure(.unsupported)
    }
    let output = AVAssetReaderTrackOutput(
      track: track,
      outputSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false, AVSampleRateKey: rate,
      ])
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate,
      AVNumberOfChannelsKey: channels, AVEncoderBitRateKey: allowed,
    ]
    guard reader.canAdd(output), writer.canApply(outputSettings: settings, forMediaType: .audio) else {
      return .failure(.unsupported)
    }
    reader.add(output)
    reader.timeRange = range
    let input = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
    guard writer.canAdd(input) else { return .failure(.unsupported) }
    writer.add(input)
    guard reader.startReading(), writer.startWriting() else {
      return stop(reader, writer, writer.error ?? reader.error)
    }
    var started = false
    while let sample = output.copyNextSampleBuffer() {
      let time = CMSampleBufferGetPresentationTimeStamp(sample)
      if !started {
        writer.startSession(atSourceTime: time)
        started = true
      }
      while !input.isReadyForMoreMediaData, writer.status == .writing, !cancelled {
        Thread.sleep(forTimeInterval: 0.002)
      }
      if cancelled { return stop(reader, writer, nil, .cancelled) }
      guard writer.status == .writing, input.append(sample) else {
        return stop(reader, writer, writer.error)
      }
      report((time - range.start).seconds / range.duration.seconds)
    }
    if cancelled { return stop(reader, writer, nil, .cancelled) }
    guard started, reader.status == .completed else { return stop(reader, writer, reader.error) }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if cancelled { return .failure(.cancelled) }
    return writer.status == .completed
      ? .success(()) : .failure(writer.error.map(Self.full) == true ? .full : .unsupported)
  }

  private func stop(
    _ reader: AVAssetReader, _ writer: AVAssetWriter, _ error: Error?, _ failure: Failure = .unsupported
  ) -> Result<Void, Failure> {
    reader.cancelReading()
    if writer.status == .writing { writer.cancelWriting() }
    return .failure(error.map(Self.full) == true ? .full : failure)
  }

  /// The highest bitrate the encoder has that is not above [wanted]. A writer
  /// raises an exception for any other.
  private static func bitrate(_ wanted: Int, rate: Int, channels: Int) -> Int? {
    guard
      let pcm = AVAudioFormat(
        commonFormat: .pcmFormatInt16, sampleRate: Double(rate),
        channels: AVAudioChannelCount(channels), interleaved: true),
      let aac = AVAudioFormat(settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
      ]),
      let rates = AVAudioConverter(from: pcm, to: aac)?.applicableEncodeBitRates?.map(\.intValue)
        .filter({ $0 > 0 })
    else { return nil }
    return rates.filter { $0 <= wanted }.max() ?? rates.min()
  }
}
