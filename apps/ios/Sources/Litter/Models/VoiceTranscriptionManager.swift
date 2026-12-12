import AVFoundation
import Observation
import Speech

@MainActor
@Observable
final class VoiceTranscriptionManager {
    var isRecording = false
    var isTranscribing = false
    var audioLevel: Float = 0
    var error: String?

    @ObservationIgnored private var audioEngine: AVAudioEngine?
    @ObservationIgnored private var bufferCollector = AudioBufferCollector()
    @ObservationIgnored private var localTask: Task<Void, Never>?
    private var localLocale: Locale?

    private static let targetSampleRate: Double = 24000
    private static let transcribeModel = "gpt-4o-mini-transcribe"

    func requestMicPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    @available(iOS 26.0, *)
    func startOnDevice() {
        guard !isRecording, !isTranscribing else { return }
        runOnDevice {
            let locale = try await LocalDictation.installedLocale()
            try Task.checkCancellation()
            guard await self.requestMicPermission() else { throw LocalDictation.microphone }
            return locale
        } deliver: { locale in
            self.startRecording()
            if self.isRecording { self.localLocale = locale }
        }
    }

    @available(iOS 26.0, *)
    func finishOnDevice(insert: @escaping (String) -> Void) {
        guard let locale = localLocale, isRecording else { return }
        teardownEngine()
        let audio = bufferCollector
        bufferCollector = AudioBufferCollector()
        runOnDevice {
            try await LocalDictation.transcribe(audio, locale: locale)
        } deliver: { text in
            insert(text)
        }
    }

    @discardableResult
    func runOnDevice<Value>(
        _ work: @escaping @MainActor () async throws -> Value,
        deliver: @escaping @MainActor (Value) -> Void
    ) -> Task<Void, Never> {
        error = nil
        isTranscribing = true
        let task = Task {
            let result: Result<Value, Error>
            do {
                try Task.checkCancellation()
                result = .success(try await work())
            } catch {
                result = .failure(error)
            }
            guard !Task.isCancelled else { return }
            localTask = nil
            localLocale = nil
            isTranscribing = false
            switch result {
            case .success(let value): deliver(value)
            case .failure(let error): self.error = error.localizedDescription
            }
        }
        localTask = task
        return task
    }

    var isOnDevice: Bool { localLocale != nil || localTask != nil }

    func cancelOnDevice() {
        guard isOnDevice else { return }
        cancelRecording()
    }

    func startRecording() {
        guard !isRecording, !isTranscribing else { return }
        bufferCollector = AudioBufferCollector()
        error = nil

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, options: .defaultToSpeaker)
            try session.setActive(true)
        } catch {
            self.error = "Failed to configure audio session."
            return
        }

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            self.error = "No microphone is available."
            teardownEngine()
            return
        }
        let collector = bufferCollector

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            guard collector.append(buffer), let self else { return }
            let level = Self.rms(buffer: buffer)
            Task { @MainActor in
                if self.isRecording, self.bufferCollector === collector { self.audioLevel = level }
            }
        }

        audioEngine = engine
        do {
            try engine.start()
        } catch {
            teardownEngine()
            self.error = "Failed to start audio engine."
            return
        }

        isRecording = true
    }

    func stopAndTranscribe(authMethod: AuthMode?, authToken: String?) async -> String? {
        guard isRecording, !isOnDevice else { return nil }
        teardownEngine()

        guard let wav = encodeWAV() else {
            error = "Failed to encode audio."
            return nil
        }

        guard let authToken, !authToken.isEmpty else {
            error = "Not logged in."
            return nil
        }

        isTranscribing = true
        defer { isTranscribing = false }

        do {
            return try await transcribe(wav: wav, authMethod: authMethod, token: authToken)
        } catch let err {
            self.error = err.localizedDescription
            return nil
        }
    }

    func cancelRecording() {
        localTask?.cancel()
        localTask = nil
        localLocale = nil
        isTranscribing = false
        if isRecording { teardownEngine() }
        bufferCollector = AudioBufferCollector()
    }

    // MARK: - Private

    private func teardownEngine() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        isRecording = false
        audioLevel = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func encodeWAV() -> Data? {
        let buffers = bufferCollector.drain()
        guard let first = buffers.first else { return nil }

        let srcRate = first.format.sampleRate
        let targetRate = Self.targetSampleRate

        var allSamples = [Float]()
        for buf in buffers {
            guard let data = buf.floatChannelData?[0] else { continue }
            allSamples.append(contentsOf: UnsafeBufferPointer(start: data, count: Int(buf.frameLength)))
        }
        guard !allSamples.isEmpty else { return nil }

        let resampled: [Int16]
        if abs(srcRate - targetRate) < 1.0 {
            resampled = allSamples.map { Self.floatToInt16($0) }
        } else {
            let ratio = targetRate / srcRate
            let outCount = Int(Double(allSamples.count) * ratio)
            var out = [Int16](repeating: 0, count: outCount)
            for i in 0..<outCount {
                let srcIdx = Double(i) / ratio
                let idx = Int(srcIdx)
                let frac = Float(srcIdx - Double(idx))
                let s0 = allSamples[min(idx, allSamples.count - 1)]
                let s1 = allSamples[min(idx + 1, allSamples.count - 1)]
                out[i] = Self.floatToInt16(s0 + frac * (s1 - s0))
            }
            resampled = out
        }

        guard Float(resampled.count) / Float(targetRate) >= 0.5 else { return nil }

        let dataSize = resampled.count * 2
        var wav = Data(capacity: 44 + dataSize)
        wav.append(contentsOf: "RIFF".utf8)
        wav.appendLE(UInt32(36 + dataSize))
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "fmt ".utf8)
        wav.appendLE(UInt32(16))
        wav.appendLE(UInt16(1)) // PCM
        wav.appendLE(UInt16(1)) // mono
        wav.appendLE(UInt32(UInt32(targetRate)))
        wav.appendLE(UInt32(UInt32(targetRate) * 2)) // byte rate
        wav.appendLE(UInt16(2)) // block align
        wav.appendLE(UInt16(16)) // bits per sample
        wav.append(contentsOf: "data".utf8)
        wav.appendLE(UInt32(dataSize))
        resampled.withUnsafeBufferPointer { ptr in
            wav.append(contentsOf: UnsafeRawBufferPointer(ptr))
        }
        return wav
    }

    private func transcribe(wav: Data, authMethod: AuthMode?, token: String) async throws -> String {
        let isChatGPT = authMethod == .chatgpt || authMethod == .chatgptAuthTokens

        let url: URL
        if isChatGPT {
            url = URL(string: "https://chatgpt.com/backend-api/transcribe")!
        } else {
            url = URL(string: "https://api.openai.com/v1/audio/transcriptions")!
        }

        let boundary = UUID().uuidString
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/wav\r\n\r\n".data(using: .utf8)!)
        body.append(wav)
        body.append("\r\n".data(using: .utf8)!)
        if !isChatGPT {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"model\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(Self.transcribeModel)\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw NSError(domain: "Transcription", code: status, userInfo: [
                NSLocalizedDescriptionKey: "Transcription failed (\(status))"
            ])
        }

        struct TranscriptionResponse: Decodable { let text: String }
        return try JSONDecoder().decode(TranscriptionResponse.self, from: data).text
    }

    private static func floatToInt16(_ v: Float) -> Int16 {
        Int16(max(-1, min(1, v)) * Float(Int16.max))
    }

    private static func rms(buffer: AVAudioPCMBuffer) -> Float {
        guard let data = buffer.floatChannelData?[0] else { return 0 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<count { sum += data[i] * data[i] }
        return min(sqrtf(sum / Float(count)) * 3, 1.0)
    }
}

@available(iOS 26.0, *)
enum LocalDictation: LocalizedError {
    case unsupported, missingLanguage, microphone, noAudio

    var errorDescription: String? {
        switch self {
        case .unsupported: "This device does not support local dictation."
        case .missingLanguage: "The speech model for your device language is not installed or supported."
        case .microphone: "Allow microphone access in Settings to dictate on this device."
        case .noAudio: "No speech detected. Try recording again."
        }
    }

    static func installedLocale() async throws -> Locale {
        guard SpeechTranscriber.isAvailable else { throw unsupported }
        return try await match(
            SpeechTranscriber.supportedLocale(equivalentTo: .current),
            installed: SpeechTranscriber.installedLocales
        )
    }

    static func match(_ locale: Locale?, installed: [Locale]) throws -> Locale {
        guard let locale, installed.contains(where: {
            $0.identifier(.bcp47) == locale.identifier(.bcp47)
        }) else { throw missingLanguage }
        return locale
    }

    fileprivate static func transcribe(_ audio: AudioBufferCollector, locale: Locale) async throws -> String {
        try Task.checkCancellation()
        let speech = SpeechTranscriber(locale: locale, preset: .transcription)
        let buffers = audio.drain()
        guard let source = buffers.first?.format,
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [speech], considering: source),
              let converter = AVAudioConverter(from: source, to: format) else { throw noAudio }

        let analyzer = SpeechAnalyzer(modules: [speech])
        let (input, feed) = AsyncStream<AnalyzerInput>.makeStream()
        let result = Task {
            var text = ""
            for try await segment in speech.results {
                text += String(segment.text.characters)
            }
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return try await withTaskCancellationHandler {
            do {
                try await analyzer.start(inputSequence: input)
                try convert(buffers, with: converter, into: feed)
                feed.finish()
                try await analyzer.finalizeAndFinishThroughEndOfInput()
                let text = try await result.value
                guard !text.isEmpty else { throw noAudio }
                return text
            } catch {
                feed.finish()
                result.cancel()
                await analyzer.cancelAndFinishNow()
                throw error
            }
        } onCancel: {
            feed.finish()
            result.cancel()
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    private static func convert(
        _ buffers: [AVAudioPCMBuffer],
        with converter: AVAudioConverter,
        into feed: AsyncStream<AnalyzerInput>.Continuation
    ) throws {
        var next = buffers.makeIterator()
        while true {
            try Task.checkCancellation()
            guard let out = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: 4096) else {
                throw noAudio
            }
            var error: NSError?
            let state = converter.convert(to: out, error: &error) { _, status in
                let buffer = next.next()
                status.pointee = buffer == nil ? .endOfStream : .haveData
                return buffer
            }
            if let error { throw error }
            if out.frameLength > 0 { feed.yield(AnalyzerInput(buffer: out)) }
            if state == .endOfStream { return }
            guard state == .haveData else { throw noAudio }
        }
    }
}

private final class AudioBufferCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var buffers: [AVAudioPCMBuffer] = []
    private var lastLevelUpdate: CFAbsoluteTime = 0

    func append(_ buffer: AVAudioPCMBuffer) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        buffers.append(buffer)
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastLevelUpdate > 0.05 else { return false }
        lastLevelUpdate = now
        return true
    }

    func drain() -> [AVAudioPCMBuffer] {
        lock.lock()
        let result = buffers
        buffers = []
        lock.unlock()
        return result
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }
}
