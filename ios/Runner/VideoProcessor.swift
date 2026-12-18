import AVFoundation
import Flutter

final class VideoProcessor {
  private static let outputs: [String: AVFileType] = ["mp4": .mp4, "mov": .mov, "m4v": .m4v]
  private var active: AVAssetExportSession?
  private var preparing = false
  private let reader = DispatchQueue(label: "com.ma.toolix.video.read", qos: .userInitiated)

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/video", binaryMessenger: messenger)
    channel.setMethodCallHandler(VideoProcessor().handle)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "progress":
      result(active.map { Double($0.progress) })
    case "cancel":
      if preparing { active = nil }
      active?.cancelExport()
      result(nil)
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
        var info: [String: Any] = ["width": Int(size.width.rounded()), "height": Int(size.height.rounded())]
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

  private static func bounds(_ track: AVAssetTrack) -> CGRect {
    CGRect(origin: .zero, size: track.naturalSize).applying(track.preferredTransform).standardized
  }

  private static func composition(_ asset: AVAsset, args: [String: Any]) -> AVVideoComposition? {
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
    composition.frameDuration = CMTime(seconds: fps > 0 ? 1 / fps : 1 / 30, preferredTimescale: 60000)
    return composition
  }

  private func export(_ session: AVAssetExportSession, asset: AVAsset, url: URL, result: @escaping FlutterResult) {
    session.exportAsynchronously {
      let copy = AVURLAsset(url: url)
      let valid = session.status == .completed && !copy.tracks(withMediaType: .video).isEmpty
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
