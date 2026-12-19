import AVFoundation
import Flutter

/// The demo catalog consists of eight mono MP3s at 22.05 kHz. Decode
/// once per source and render adjacent tracks into one continuous buffer.
/// Network streams outside this catalog stay on the normal player.
final class SidewaveMixer {
  private let engine = AVAudioEngine()
  private let player = AVAudioPlayerNode()
  private let tone = AVAudioUnitEQ(numberOfBands: 3)
  private let pitch = AVAudioUnitTimePitch()
  private let worker = DispatchQueue(label: "app.sidewave.mixer.decode", qos: .userInitiated)
  private var cache: [String: AVAudioPCMBuffer] = [:] // worker queue only
  private var revision = 0
  private var offset = 0.0
  private var last = 0.0
  private var end = 0.0
  private var connected = false
  private var channel: FlutterMethodChannel
  private let rate = 22050.0

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "app.sidewave/mixer", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    engine.attach(player)
    engine.attach(tone)
    engine.attach(pitch)
    let kinds: [AVAudioUnitEQFilterType] = [.lowShelf, .parametric, .highShelf]
    let hz: [Float] = [180, 1000, 5000]
    for (i, band) in tone.bands.enumerated() {
      band.filterType = kinds[i]
      band.frequency = hz[i]
      band.bandwidth = 1.5
      band.bypass = false
    }
  }

  private func setTone(_ values: [NSNumber]) {
    guard values.count == 3 else { return }
    let gains = values.map { min(Float(6), max(Float(-6), $0.floatValue)) }
    tone.globalGain = -max(0, gains.max() ?? 0)
    for (i, gain) in gains.enumerated() { tone.bands[i].gain = gain }
  }

  private func stop() {
    revision += 1
    player.stop()
    engine.stop()
    last = 0
    end = 0
  }

  private enum MixError: Error { case invalidSample, invalidPlan }
  private func read(_ id: String) throws -> AVAudioPCMBuffer {
    if let existing = cache[id] { return existing }
    guard id.range(of: "^[a-z0-9-]+$", options: .regularExpression) != nil else { throw MixError.invalidSample }
    let key = FlutterDartProject.lookupKey(forAsset: "assets/previews/\(id).mp3")
    guard let fileURL = Bundle.main.url(forResource: key, withExtension: nil) else { throw MixError.invalidSample }
    let file = try AVAudioFile(forReading: fileURL, commonFormat: .pcmFormatFloat32, interleaved: false)
    guard file.processingFormat.channelCount == 1, file.processingFormat.sampleRate == rate,
          file.length > 0, file.length <= 220500,
          let pcm = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
    else { throw MixError.invalidSample }
    try file.read(into: pcm)
    guard pcm.frameLength > 0 else { throw MixError.invalidSample }
    cache[id] = pcm
    return pcm
  }

  private func mix(ids: [String], fade: Double, at: Double) throws -> (AVAudioPCMBuffer, [[Double]], Double) {
    guard (1...8).contains(ids.count) else { throw MixError.invalidPlan }
    let samples = try ids.map { try read($0) }
    var starts = [Int](), overlaps = [Int](), count = 0
    var spans = [[Double]]()
    for (i, sample) in samples.enumerated() {
      let length = Int(sample.frameLength)
      let overlap = i == 0 ? 0 : min(Int(rate * fade / 1000), length / 2, Int(samples[i-1].frameLength) / 2)
      starts.append(count - overlap)
      overlaps.append(overlap)
      spans.append([Double(count - overlap) * 1000 / rate, Double(length) * 1000 / rate])
      count += length - overlap
    }
    let skip = min(Int(rate * at / 1000), Int(samples[0].frameLength) - 1)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: samples[0].format, frameCapacity: AVAudioFrameCount(count - skip)),
          let output = buffer.floatChannelData?[0] else { throw MixError.invalidSample }
    buffer.frameLength = buffer.frameCapacity
    for (i, sample) in samples.enumerated() {
      guard let input = sample.floatChannelData?[0] else { throw MixError.invalidSample }
      let start = starts[i] - skip
      let first = max(0, -start)
      for j in first..<Int(sample.frameLength) {
        if j < overlaps[i] {
          let t = Float(j) / Float(overlaps[i])
          output[start+j] = output[start+j] * (1-t) + input[j] * t
        } else {
          output[start+j] = input[j]
        }
      }
    }
    return (buffer, spans, Double(skip) * 1000 / rate)
  }

  private func handle(_ call: FlutterMethodCall, _ reply: @escaping FlutterResult) {
    let data = call.arguments as? [String: Any] ?? [:]
    let speed = (data["speed"] as? NSNumber)?.floatValue ?? 1
    let bands = data["bands"] as? [NSNumber] ?? []
    switch call.method {
    case "read":
      if let time = player.lastRenderTime, let pos = player.playerTime(forNodeTime: time) {
        last = max(last, offset + Double(pos.sampleTime) * 1000 / pos.sampleRate)
      }
      reply(last)
    case "stop", "close":
      stop()
      reply(nil)
    case "tone":
      setTone(bands)
      reply(nil)
    case "rate":
      pitch.rate = speed
      reply(nil)
    case "load":
      stop()
      let token = revision
      let ids = data["ids"] as? [String] ?? []
      let fade = min(2000, max(0, (data["fade"] as? NSNumber)?.doubleValue ?? 0))
      let at = max(0, (data["at"] as? NSNumber)?.doubleValue ?? 0)
      worker.async { [self] in
        let rendered = Result { try mix(ids: ids, fade: fade, at: at) }
        DispatchQueue.main.async { [self] in
          guard revision == token else { reply([]); return }
          do {
            let (pcm, spans, start) = try rendered.get()
            if !connected {
              engine.connect(player, to: pitch, format: pcm.format)
              engine.connect(pitch, to: tone, format: pcm.format)
              engine.connect(tone, to: engine.mainMixerNode, format: pcm.format)
              connected = true
            }
            try AVAudioSession.sharedInstance().setActive(true)
            pitch.rate = speed
            setTone(bands)
            offset = start
            last = start
            end = start + Double(pcm.frameLength) * 1000 / rate
            try engine.start()
            player.scheduleBuffer(pcm, at: nil, options: [], completionCallbackType: .dataPlayedBack) { [weak self] _ in
              DispatchQueue.main.async {
                guard let self = self, self.revision == token else { return }
                self.last = self.end + 1
              }
            }
            player.play()
            reply(spans)
          } catch {
            stop()
            reply(FlutterError(code: "audio", message: "Unable to prepare the sample mix.", details: nil))
          }
        }
      }
    default: reply(FlutterMethodNotImplemented)
    }
  }
}
