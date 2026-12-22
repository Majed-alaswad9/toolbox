import Flutter
import OnnxRuntimeBindings

/// Runs the bundled models that read and hear text. Everything around them is Dart.
/// Models stay loaded until "close", because one photo needs a run for every
/// line.
enum TextModels {
  private static let queue = DispatchQueue(label: "com.ma.toolix.text", qos: .userInitiated)
  private static let models: Set = ["ppocrv5_det", "ppocrv5_arabic", "ppocrv5_latin"]
  // Only touched on [queue].
  private static var environment: ORTEnv?
  private static var sessions = [String: ORTSession]()
  private static var spoken: SpokenWords?

  private struct Failure: Error {}

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.ma.toolix/text", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard ["run", "listen", "close"].contains(call.method) else {
        return result(FlutterMethodNotImplemented)
      }
      let args = call.arguments as? [String: Any] ?? [:]
      queue.async {
        let response: Any? = autoreleasepool {
          if call.method == "close" {
            sessions.removeAll()
            spoken = nil
            environment = nil
            return nil
          }
          do {
            return call.method == "listen" ? try listen(args) : try run(args)
          } catch {
            return FlutterError(code: "io", message: nil, details: nil)
          }
        }
        DispatchQueue.main.async { result(response) }
      }
    }
  }

  private static func listen(_ args: [String: Any]) throws -> FlutterStandardTypedData {
    guard let language = args["language"] as? String, SpokenWords.languages.contains(language),
      let samples = args["samples"] as? FlutterStandardTypedData, !samples.data.isEmpty
    else { throw Failure() }
    if spoken?.language != language {
      spoken = nil
      spoken = try SpokenWords(language, environment: shared())
    }
    guard let words = try spoken?.recognize(samples.data) else { throw Failure() }
    return FlutterStandardTypedData(int32: words.withUnsafeBufferPointer { Data(buffer: $0) })
  }

  private static func shared() throws -> ORTEnv {
    if let environment { return environment }
    let created = try ORTEnv(loggingLevel: .warning)
    environment = created
    return created
  }

  private static func run(_ args: [String: Any]) throws -> [String: Any] {
    guard let model = args["model"] as? String,
      let input = args["input"] as? FlutterStandardTypedData,
      let shape = args["shape"] as? [NSNumber],
      input.data.count == shape.reduce(MemoryLayout<Float>.size, { $0 * $1.intValue })
    else { throw Failure() }
    let session = try session(model)
    guard let name = try session.inputNames().first, let output = try session.outputNames().first
    else { throw Failure() }
    let tensor = try ORTValue(
      tensorData: NSMutableData(data: input.data), elementType: .float, shape: shape)
    let results = try session.run(
      withInputs: [name: tensor], outputNames: [output], runOptions: nil)
    guard let value = results[output] else { throw Failure() }
    let bytes = try value.tensorData()
    return [
      "values": FlutterStandardTypedData(float32: Data(bytes: bytes.bytes, count: bytes.length)),
      "shape": try value.tensorTypeAndShapeInfo().shape,
    ]
  }

  private static func session(_ model: String) throws -> ORTSession {
    if let session = sessions[model] { return session }
    let key = FlutterDartProject.lookupKey(forAsset: "assets/models/\(model).onnx")
    guard models.contains(model), let path = Bundle.main.path(forResource: key, ofType: nil)
    else { throw Failure() }
    let options = try ORTSessionOptions()
    try options.setIntraOpNumThreads(
      Int32(min(4, max(1, ProcessInfo.processInfo.activeProcessorCount))))
    let session = try ORTSession(env: shared(), modelPath: path, sessionOptions: options)
    sessions[model] = session
    return session
  }
}
