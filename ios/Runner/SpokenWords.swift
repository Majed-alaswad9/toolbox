import Flutter
import OnnxRuntimeBindings

/// Runs the bundled Moonshine model of one language. Takes a short piece of
/// 16 kHz mono sound and returns the numbers of its word pieces. Cutting the
/// sound and spelling the words are Dart.
final class SpokenWords {
  static let languages: Set = ["ar", "en"]
  private static let block = 1280
  private static let width = 320
  private static let layers = 6
  private static let heads = 8
  private static let begin: Int64 = 1
  private static let end: Int64 = 2

  private struct Failure: Error {}

  let language: String
  private let frontend: ORTSession
  private let encoder: ORTSession
  private let adapter: ORTSession
  private let cross: ORTSession
  private let decoder: ORTSession
  private let weights: [String: ORTValue]

  init(_ language: String, environment: ORTEnv) throws {
    self.language = language
    let options = try ORTSessionOptions()
    try options.setIntraOpNumThreads(
      Int32(min(4, max(1, ProcessInfo.processInfo.activeProcessorCount))))
    func open(_ part: String) throws -> ORTSession {
      let key = FlutterDartProject.lookupKey(
        forAsset: "assets/models/moonshine_\(language)_\(part).ort")
      guard let path = Bundle.main.path(forResource: key, ofType: nil) else { throw Failure() }
      return try ORTSession(env: environment, modelPath: path, sessionOptions: options)
    }
    frontend = try open("frontend.model")
    encoder = try open("encoder")
    adapter = try open("adapter")
    cross = try open("cross_kv")
    decoder = try open("decoder_kv")
    // The frontend's weights are the outputs of a model without inputs.
    let stored = try open("frontend.weights")
    weights = try stored.run(
      withInputs: [:], outputNames: Set(stored.outputNames()), runOptions: nil)
  }

  func recognize(_ samples: Data) throws -> [Int32] {
    // The frontend reads whole blocks of 80 ms.
    let size = Self.block * MemoryLayout<Float>.size
    let sound = NSMutableData(data: samples)
    sound.length = (samples.count + size - 1) / size * size
    let frames = sound.length / MemoryLayout<Float>.size
    var inputs = weights
    inputs["audio_chunk"] = try ORTValue(
      tensorData: sound, elementType: .float, shape: [1, NSNumber(value: frames)])
    inputs["sample_buffer"] = try Self.zeros([1, 79])
    inputs["sample_len"] = try Self.number(0, [1])
    inputs["conv1_buffer"] = try Self.zeros([1, Self.width, 4])
    inputs["conv2_buffer"] = try Self.zeros([1, Self.width * 2, 4])
    inputs["frame_count"] = try Self.number(0, [1])
    let features = try Self.run(frontend, inputs, "features")
    let encoded = try Self.run(encoder, ["features": features], "encoded")
    let memory = try Self.run(
      adapter, ["encoded": encoded, "pos_offset": Self.number(0, [1])], "memory")
    let keys = try cross.run(
      withInputs: ["memory": memory], outputNames: ["k_cross", "v_cross"], runOptions: nil)
    guard let keyed = keys["k_cross"], let valued = keys["v_cross"] else { throw Failure() }
    let heard = try memory.tensorTypeAndShapeInfo().shape[1].doubleValue
    return try decode(keyed, valued, seconds: heard * 0.02)
  }

  /// Picks the likeliest word piece until the model says that it is done.
  private func decode(_ keys: ORTValue, _ values: ORTValue, seconds: Double) throws -> [Int32] {
    let empty: [NSNumber] = [
      NSNumber(value: Self.layers), 1, NSNumber(value: Self.heads), 0,
      NSNumber(value: Self.width / Self.heads),
    ]
    // Never empty, because a tensor needs an address even without values.
    let nothing = NSMutableData(length: MemoryLayout<Float>.size)!
    var pastKeys = try ORTValue(tensorData: nothing, elementType: .float, shape: empty)
    var pastValues = try ORTValue(tensorData: nothing, elementType: .float, shape: empty)
    var words = [Int32]()
    var word = Self.begin
    // Speech is never faster than this. Without a limit the model can repeat
    // itself forever on a short or noisy piece.
    for _ in 0..<Int((seconds * 6.5).rounded(.up)) {
      let done = try autoreleasepool { () -> Bool in
        let next = try decoder.run(
          withInputs: [
            "token": Self.number(word, [1, 1]), "k_self": pastKeys, "v_self": pastValues,
            "out_k_cross": keys, "out_v_cross": values,
          ],
          outputNames: ["logits", "out_k_self", "out_v_self"], runOptions: nil)
        guard let scores = next["logits"], let nextKeys = next["out_k_self"],
          let nextValues = next["out_v_self"]
        else { throw Failure() }
        pastKeys = nextKeys
        pastValues = nextValues
        word = try Self.likeliest(scores)
        if word == Self.end { return true }
        words.append(Int32(word))
        return false
      }
      if done { break }
    }
    return words
  }

  private static func likeliest(_ scores: ORTValue) throws -> Int64 {
    let data = try scores.tensorData()
    let count = data.length / MemoryLayout<Float>.size
    let values = data.bytes.bindMemory(to: Float.self, capacity: count)
    var best = 0
    for i in 1..<count where values[i] > values[best] { best = i }
    return Int64(best)
  }

  private static func run(_ session: ORTSession, _ inputs: [String: ORTValue], _ output: String)
    throws -> ORTValue
  {
    let results = try session.run(withInputs: inputs, outputNames: [output], runOptions: nil)
    guard let value = results[output] else { throw Failure() }
    return value
  }

  private static func zeros(_ shape: [Int]) throws -> ORTValue {
    let bytes = shape.reduce(MemoryLayout<Float>.size, *)
    return try ORTValue(
      tensorData: NSMutableData(length: bytes)!, elementType: .float,
      shape: shape.map { NSNumber(value: $0) })
  }

  private static func number(_ value: Int64, _ shape: [NSNumber]) throws -> ORTValue {
    var value = value
    return try ORTValue(
      tensorData: NSMutableData(bytes: &value, length: MemoryLayout<Int64>.size),
      elementType: .int64, shape: shape)
  }
}
