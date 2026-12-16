import Flutter
import ImageIO
import OnnxRuntimeBindings
import UIKit
import UniformTypeIdentifiers

/// Sizes always describe the photo as displayed, after EXIF rotation.
enum ImageCodec {
  private static let queue = DispatchQueue(label: "com.ma.toolix.images", qos: .userInitiated)
  private static let maxEdge = 4096

  private struct Failure: Error {
    let code: String
  }

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/images", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard ["preview", "encode", "canWriteHeic", "segment"].contains(call.method) else {
        return result(FlutterMethodNotImplemented)
      }
      let args = call.arguments as? [String: Any] ?? [:]
      queue.async {
        let response: Any? = autoreleasepool {
          do {
            if call.method == "segment" { return try segment(args) }
            if call.method == "canWriteHeic" { return probeHeic() }
            return call.method == "preview" ? try preview(args) : try encode(args)
          } catch {
            let code = (error as? Failure)?.code ?? "io"
            return FlutterError(code: code, message: nil, details: nil)
          }
        }
        DispatchQueue.main.async { result(response) }
      }
    }
  }

  private static func segment(_ args: [String: Any]) throws -> FlutterStandardTypedData {
    let key = FlutterDartProject.lookupKey(forAsset: "assets/models/u2netp.onnx")
    guard let path = Bundle.main.path(forResource: key, ofType: nil),
      let input = args["input"] as? FlutterStandardTypedData,
      input.data.count == 3 * 320 * 320 * MemoryLayout<Float>.size
    else { throw Failure(code: "io") }
    let environment = try ORTEnv(loggingLevel: .warning)
    let options = try ORTSessionOptions()
    try options.setIntraOpNumThreads(2)
    let session = try ORTSession(env: environment, modelPath: path, sessionOptions: options)
    guard let name = try session.inputNames().first, let output = try session.outputNames().first
    else { throw Failure(code: "io") }
    let tensor = try ORTValue(tensorData: NSMutableData(data: input.data),
      elementType: .float, shape: [1, 3, 320, 320])
    let results = try session.run(withInputs: [name: tensor], outputNames: [output], runOptions: nil)
    guard let mask = results[output] else { throw Failure(code: "io") }
    let bytes = try mask.tensorData()
    return FlutterStandardTypedData(float32: Data(bytes: bytes.bytes, count: bytes.length))
  }

  private static func preview(_ args: [String: Any]) throws -> Any? {
    guard let edge = args["edge"] as? Int, (1...maxEdge).contains(edge) else {
      throw Failure(code: "unsupported")
    }
    let photo = try Photo(args)
    let scale = min(1, Double(edge) / Double(max(photo.width, photo.height)))
    try write(
      photo, args,
      width: max(1, Int((Double(photo.width) * scale).rounded())),
      height: max(1, Int((Double(photo.height) * scale).rounded())),
      // Keep the source's kind, so previews show transparency.
      type: photo.mimeType == "image/png" ? .png : .jpeg, quality: 96,
      region: CGRect(x: 0, y: 0, width: photo.width, height: photo.height))
    return ["width": photo.width, "height": photo.height, "mimeType": photo.mimeType]
  }

  private static func encode(_ args: [String: Any]) throws -> Any? {
    let photo = try Photo(args)
    let region = try crop(args, photo)
    let turns = args["quarterTurns"] as? Int ?? 0
    let radians = args["radians"] as? Double ?? 0
    let zoom = args["zoom"] as? Double ?? 1
    guard (0...3).contains(turns), abs(radians) <= .pi / 4, (1...4097).contains(zoom) else { throw Failure(code: "unsupported") }
    guard let width = args["width"] as? Int, let height = args["height"] as? Int,
      let quality = args["quality"] as? Int, let format = args["format"] as? String,
      let type = ["jpg": UTType.jpeg, "png": .png, "heic": .heic][format],
      (1...min(maxEdge, Int(region.width))).contains(width),
      (1...min(maxEdge, Int(region.height))).contains(height),
      (1...100).contains(quality)
    else { throw Failure(code: "unsupported") }
    try write(
      photo, args, width: width, height: height, type: type, quality: quality, region: region, turns: turns, radians: radians, zoom: zoom)
    return nil
  }

  /// The part of the displayed photo to keep, in its pixels.
  private static func crop(_ args: [String: Any], _ photo: Photo) throws -> CGRect {
    let full = CGRect(x: 0, y: 0, width: photo.width, height: photo.height)
    guard let left = args["cropLeft"] as? Int else { return full }
    guard let top = args["cropTop"] as? Int, let width = args["cropWidth"] as? Int,
      let height = args["cropHeight"] as? Int, width > 0, height > 0,
      full.contains(CGRect(x: left, y: top, width: width, height: height))
    else { throw Failure(code: "unsupported") }
    return CGRect(x: left, y: top, width: width, height: height)
  }

  private struct Photo {
    let source: CGImageSource
    let width: Int
    let height: Int
    let mimeType: String

    init(_ args: [String: Any]) throws {
      guard let path = args["source"] as? String,
        let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
        let identifier = CGImageSourceGetType(source) as String?,
        let type = UTType(identifier), [UTType.jpeg, .png, .heic, .heif].contains(type),
        let mimeType = type.preferredMIMEType,
        CGImageSourceGetCount(source) == 1,
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
        let width = properties[kCGImagePropertyPixelWidth] as? Int,
        let height = properties[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0
      else { throw Failure(code: "unsupported") }
      let turned = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
      self.source = source
      self.width = turned ? height : width
      self.height = turned ? width : height
      self.mimeType = mimeType
    }
  }

  /// Decodes the whole photo near the scale of [region] to [width] × [height],
  /// so cropping a small region keeps its full detail.
  private static func write(
    _ photo: Photo, _ args: [String: Any], width: Int, height: Int, type: UTType, quality: Int,
    region: CGRect, turns: Int = 0, radians: Double = 0, zoom: Double = 1
  ) throws {
    guard let path = args["target"] as? String else { throw Failure(code: "unsupported") }
    guard !FileManager.default.fileExists(atPath: path) else { throw Failure(code: "io") }
    let target = URL(fileURLWithPath: path)
    let scale = max(Double(width) / region.width, Double(height) / region.height)
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceThumbnailMaxPixelSize: Int(
        (Double(max(photo.width, photo.height)) * scale).rounded(.up)),
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
    ]
    guard
      let decoded = CGImageSourceCreateThumbnailAtIndex(photo.source, 0, options as CFDictionary)
    else { throw Failure(code: "unsupported") }
    // The decoder picks its own size, so measure the scale it produced.
    let actual = CGFloat(decoded.width) / CGFloat(photo.width)
    let kept = CGRect(
      x: (region.minX * actual).rounded(), y: (region.minY * actual).rounded(),
      width: max(1, (region.width * actual).rounded()),
      height: max(1, (region.height * actual).rounded())
    ).intersection(CGRect(x: 0, y: 0, width: decoded.width, height: decoded.height))
    guard let thumbnail = decoded.cropping(to: kept) else { throw Failure(code: "unsupported") }
    let outputWidth = turns.isMultiple(of: 2) ? width : height
    let outputHeight = turns.isMultiple(of: 2) ? height : width
    let alpha: CGImageAlphaInfo = type == .png ? .premultipliedLast : .noneSkipLast
    guard
      let context = CGContext(
        data: nil, width: outputWidth, height: outputHeight, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: alpha.rawValue)
    else { throw Failure(code: "tooLarge") }
    let flipX = args["flipX"] as? Bool ?? false
    let flipY = args["flipY"] as? Bool ?? false
    if turns != 0 || radians != 0 || flipX || flipY {
      // Core Graphics has an upward y-axis, so clockwise angles are negative.
      context.translateBy(x: CGFloat(outputWidth) / 2, y: CGFloat(outputHeight) / 2)
      // Reflect in output coordinates, independently of EXIF and user rotation.
      context.scaleBy(x: flipX ? -1 : 1, y: flipY ? -1 : 1)
      context.rotate(by: -CGFloat(turns) * .pi / 2 - CGFloat(radians))
      context.scaleBy(x: CGFloat(zoom), y: CGFloat(zoom))
      context.translateBy(x: -CGFloat(width) / 2, y: -CGFloat(height) / 2)
    }
    let bounds = CGRect(x: 0, y: 0, width: width, height: height)
    if type != .png {
      context.setFillColor(UIColor.white.cgColor)
      context.fill(bounds)
    }
    context.interpolationQuality = .high
    context.draw(thumbnail, in: bounds)
    if let stamp = args["stamp"] as? String {
      guard let x = args["stampLeft"] as? Int, let y = args["stampTop"] as? Int,
        let w = args["stampWidth"] as? Int, let h = args["stampHeight"] as? Int,
        let opacity = args["stampOpacity"] as? Int, (1...100).contains(opacity),
        w > 0, h > 0, x >= 0, y >= 0, x <= width - w, y <= height - h,
        let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: stamp) as CFURL, nil),
        let overlay = CGImageSourceCreateImageAtIndex(source, 0, nil)
      else { throw Failure(code: "unsupported") }
      context.setAlpha(CGFloat(opacity) / 100)
      context.draw(overlay, in: CGRect(x: x, y: height - y - h, width: w, height: h))
    }
    guard let image = context.makeImage(),
      let output = CGImageDestinationCreateWithURL(
        target as CFURL, type.identifier as CFString, 1, nil)
    else { throw writeFailure(target) }
    // Render pixels only. Never copy GPS or other source metadata.
    let properties = [kCGImageDestinationLossyCompressionQuality: Double(quality) / 100]
    CGImageDestinationAddImage(output, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(output) else { throw writeFailure(target) }
  }

  private static func probeHeic() -> Bool {
    let data = NSMutableData()
    guard (CGImageDestinationCopyTypeIdentifiers() as? [String])?.contains(UTType.heic.identifier) == true,
      let context = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8,
        bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
      let image = context.makeImage(),
      let output = CGImageDestinationCreateWithData(data, UTType.heic.identifier as CFString, 1, nil)
    else { return false }
    CGImageDestinationAddImage(output, image, nil)
    guard CGImageDestinationFinalize(output),
      let source = CGImageSourceCreateWithData(data, nil) else { return false }
    return CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
  }

  private static func writeFailure(_ target: URL) -> Failure {
    let available = try? target.deletingLastPathComponent()
      .resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity
    return Failure(code: errno == ENOSPC || available == 0 ? "ENOSPC" : "io")
  }
}
