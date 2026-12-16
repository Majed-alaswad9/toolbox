import Flutter
import ImageIO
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
      guard ["preview", "encode", "canWriteHeic"].contains(call.method) else {
        return result(FlutterMethodNotImplemented)
      }
      let args = call.arguments as? [String: Any] ?? [:]
      queue.async {
        let response: Any? = autoreleasepool {
          do {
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
      type: photo.mimeType == "image/png" ? .png : .jpeg, quality: 96)
    return ["width": photo.width, "height": photo.height, "mimeType": photo.mimeType]
  }

  private static func encode(_ args: [String: Any]) throws -> Any? {
    let photo = try Photo(args)
    guard let width = args["width"] as? Int, let height = args["height"] as? Int,
      let quality = args["quality"] as? Int, let format = args["format"] as? String,
      let type = ["jpg": UTType.jpeg, "png": .png, "heic": .heic][format],
      (1...min(maxEdge, photo.width)).contains(width),
      (1...min(maxEdge, photo.height)).contains(height),
      (1...100).contains(quality)
    else { throw Failure(code: "unsupported") }
    try write(photo, args, width: width, height: height, type: type, quality: quality)
    return nil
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

  private static func write(
    _ photo: Photo, _ args: [String: Any], width: Int, height: Int, type: UTType, quality: Int
  ) throws {
    guard let path = args["target"] as? String else { throw Failure(code: "unsupported") }
    guard !FileManager.default.fileExists(atPath: path) else { throw Failure(code: "io") }
    let target = URL(fileURLWithPath: path)
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceThumbnailMaxPixelSize: max(width, height),
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
    ]
    guard
      let thumbnail = CGImageSourceCreateThumbnailAtIndex(photo.source, 0, options as CFDictionary)
    else { throw Failure(code: "unsupported") }
    let alpha: CGImageAlphaInfo = type == .png ? .premultipliedLast : .noneSkipLast
    guard
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: alpha.rawValue)
    else { throw Failure(code: "tooLarge") }
    let bounds = CGRect(x: 0, y: 0, width: width, height: height)
    if type != .png {
      context.setFillColor(UIColor.white.cgColor)
      context.fill(bounds)
    }
    context.interpolationQuality = .high
    context.draw(thumbnail, in: bounds)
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
