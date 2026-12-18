import CoreGraphics
import Flutter
import ImageIO
import UniformTypeIdentifiers

/// Renders PDF pages with Core Graphics. Sizes are in points with the page's
/// own rotation applied, and pages are drawn from their crop box.
enum PdfPages {
  private static let queue = DispatchQueue(label: "com.ma.toolix.pdf", qos: .userInitiated)
  private static let maxEdge = 4096
  // Only touched on [queue].
  private static var current: (path: String, document: CGPDFDocument)?

  private struct Failure: Error {
    let code: String
  }

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/pdf", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard ["open", "render", "close"].contains(call.method) else {
        return result(FlutterMethodNotImplemented)
      }
      let args = call.arguments as? [String: Any] ?? [:]
      queue.async {
        let response: Any? = autoreleasepool {
          do {
            switch call.method {
            case "open": return try describe(document(args))
            case "render": return try render(args)
            default:
              if current?.path == args["source"] as? String { current = nil }
              return nil
            }
          } catch {
            let code = (error as? Failure)?.code ?? "io"
            return FlutterError(code: code, message: nil, details: nil)
          }
        }
        DispatchQueue.main.async { result(response) }
      }
    }
  }

  private static func document(_ args: [String: Any]) throws -> CGPDFDocument {
    guard let path = args["source"] as? String else { throw Failure(code: "unsupported") }
    if let current, current.path == path { return current.document }
    current = nil
    guard let document = CGPDFDocument(URL(fileURLWithPath: path) as CFURL) else {
      throw Failure(code: "unsupported")
    }
    // Files with only an owner password open with an empty user password.
    if document.isEncrypted && !document.isUnlocked && !document.unlockWithPassword("") {
      throw Failure(code: "locked")
    }
    current = (path, document)
    return document
  }

  /// The displayed size of a page: its crop box, turned by its rotation.
  private static func size(_ page: CGPDFPage) -> CGSize {
    let box = page.getBoxRect(.cropBox)
    return page.rotationAngle % 180 == 0
      ? box.size : CGSize(width: box.height, height: box.width)
  }

  private static func describe(_ document: CGPDFDocument) throws -> [String: Any] {
    var sizes = [Double]()
    sizes.reserveCapacity(document.numberOfPages * 2)
    // Core Graphics numbers pages from 1.
    for number in stride(from: 1, through: document.numberOfPages, by: 1) {
      guard let page = document.page(at: number) else { throw Failure(code: "unsupported") }
      let size = size(page)
      sizes.append(Double(size.width))
      sizes.append(Double(size.height))
    }
    return ["sizes": FlutterStandardTypedData(float64: sizes.withUnsafeBufferPointer { Data(buffer: $0) })]
  }

  /// Writes the target, or returns the encoded bytes when there is none.
  private static func render(_ args: [String: Any]) throws -> Any? {
    let document = try document(args)
    guard let index = args["page"] as? Int, let width = args["width"] as? Int,
      let height = args["height"] as? Int,
      (1...maxEdge).contains(width), (1...maxEdge).contains(height),
      let page = document.page(at: index + 1)
    else { throw Failure(code: "unsupported") }
    let png = args["format"] as? String == "png"
    let quality = args["quality"] as? Int ?? 90
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw Failure(code: "tooLarge") }
    // Pages without a background are transparent. Paper is white.
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.interpolationQuality = .high
    // The bitmap and the page both have their origin at the bottom left.
    // getDrawingTransform never enlarges, so the rotation is applied here.
    let box = page.getBoxRect(.cropBox)
    let displayed = size(page)
    let sx = CGFloat(width) / displayed.width, sy = CGFloat(height) / displayed.height
    let turn: CGAffineTransform
    switch (page.rotationAngle % 360 + 360) % 360 {
    case 90: turn = CGAffineTransform(a: 0, b: -sy, c: sx, d: 0, tx: 0, ty: box.width * sy)
    case 180:
      turn = CGAffineTransform(a: -sx, b: 0, c: 0, d: -sy, tx: box.width * sx, ty: box.height * sy)
    case 270: turn = CGAffineTransform(a: 0, b: sy, c: -sx, d: 0, tx: box.height * sx, ty: 0)
    default: turn = CGAffineTransform(scaleX: sx, y: sy)
    }
    context.concatenate(turn)
    context.translateBy(x: -box.minX, y: -box.minY)
    context.clip(to: box)
    context.drawPDFPage(page)
    guard let image = context.makeImage() else { throw Failure(code: "io") }

    let type = (png ? UTType.png : UTType.jpeg).identifier as CFString
    let properties = [kCGImageDestinationLossyCompressionQuality: Double(quality) / 100]
    guard let target = args["target"] as? String else {
      let data = NSMutableData()
      guard let output = CGImageDestinationCreateWithData(data, type, 1, nil)
      else { throw Failure(code: "io") }
      CGImageDestinationAddImage(output, image, properties as CFDictionary)
      guard CGImageDestinationFinalize(output) else { throw Failure(code: "io") }
      return FlutterStandardTypedData(bytes: data as Data)
    }
    let url = URL(fileURLWithPath: target)
    guard !FileManager.default.fileExists(atPath: target) else { throw Failure(code: "io") }
    guard let output = CGImageDestinationCreateWithURL(url as CFURL, type, 1, nil)
    else { throw writeFailure(url) }
    CGImageDestinationAddImage(output, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(output) else { throw writeFailure(url) }
    return nil
  }

  private static func writeFailure(_ target: URL) -> Failure {
    let available = try? target.deletingLastPathComponent()
      .resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity
    return Failure(code: errno == ENOSPC || available == 0 ? "ENOSPC" : "io")
  }
}
