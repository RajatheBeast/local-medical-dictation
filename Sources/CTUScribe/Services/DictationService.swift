import AVFoundation
import Foundation

enum DictationError: LocalizedError {
    case microphonePermissionDenied
    case audioEngineFailed(String)
    case whisperNotFound
    case modelNotFound(String)
    case transcriptionFailed(String)

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone permission was denied. Enable Local Medical Dictation in System Settings → Privacy & Security → Microphone."
        case .audioEngineFailed(let detail):
            return "Could not start audio recording: \(detail)"
        case .whisperNotFound:
            return "whisper-cli was not found. Install it via Homebrew: `brew install whisper-cpp`."
        case .modelNotFound(let path):
            return "Whisper speech model not found at \(path)."
        case .transcriptionFailed(let detail):
            return "Local transcription failed: \(detail)"
        }
    }
}

private final class AudioRecorderWorker: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private var outputFile: AVAudioFile?
    private var tempFileURL: URL?
    private let lock = NSLock()
    private var isActive = false

    func start(onLevel: @escaping @Sendable (Float) -> Void) throws -> URL {
        let tempDir = FileManager.default.temporaryDirectory
        let wavURL = tempDir.appendingPathComponent("ctuscribe-dictation-\(UUID().uuidString).wav")

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw DictationError.audioEngineFailed("No active audio input device detected.")
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: 16_000,
            channels: 1,
            interleaved: true
        ) else {
            throw DictationError.audioEngineFailed("Failed to create 16 kHz mono audio format.")
        }

        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw DictationError.audioEngineFailed("Failed to initialize audio format converter.")
        }

        let wavSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]

        let file = try AVAudioFile(
            forWriting: wavURL,
            settings: wavSettings,
            commonFormat: .pcmFormatInt16,
            interleaved: true
        )

        lock.lock()
        self.outputFile = file
        self.tempFileURL = wavURL
        self.isActive = true
        lock.unlock()

        let bufferSize: AVAudioFrameCount = 2048
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }

            // Compute normalized mic level from input buffer
            if let channelData = buffer.floatChannelData?[0] {
                let frameLength = Int(buffer.frameLength)
                if frameLength > 0 {
                    var sum: Float = 0
                    for i in 0..<frameLength {
                        let sample = channelData[i]
                        sum += sample * sample
                    }
                    let rms = sqrt(sum / Float(frameLength))
                    let normalized = min(max(rms * 6.5, 0), 1)
                    onLevel(normalized)
                }
            }

            let ratio = targetFormat.sampleRate / inputFormat.sampleRate
            let outCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
            guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outCapacity) else {
                return
            }

            var conversionError: NSError?
            var didProvideInput = false
            converter.convert(to: converted, error: &conversionError) { _, outStatus in
                if didProvideInput {
                    outStatus.pointee = .noDataNow
                    return nil
                }
                didProvideInput = true
                outStatus.pointee = .haveData
                return buffer
            }

            if conversionError == nil, converted.frameLength > 0 {
                self.lock.lock()
                if self.isActive, let file = self.outputFile {
                    try? file.write(from: converted)
                }
                self.lock.unlock()
            }
        }

        engine.prepare()
        try engine.start()
        return wavURL
    }

    func stop() -> URL? {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()

        lock.lock()
        isActive = false
        outputFile = nil
        let url = tempFileURL
        tempFileURL = nil
        lock.unlock()

        return url
    }
}

@MainActor
final class DictationService: ObservableObject {
    @Published var isRecording = false
    @Published var isTranscribing = false
    @Published var audioLevel: Float = 0
    @Published var recordingSeconds: Int = 0
    @Published var availableWhisperModels: [String] = []

    private let recorder = AudioRecorderWorker()
    private var timer: Timer?

    static var modelsDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("CTUScribe/models", isDirectory: true)
    }

    init() {
        refreshAvailableModels()
    }

    func refreshAvailableModels() {
        let dir = Self.modelsDirectory
        let contents = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        availableWhisperModels = contents
            .filter { $0.pathExtension == "bin" }
            .map { $0.lastPathComponent }
            .sorted()
    }

    func requestMicrophonePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    continuation.resume(returning: granted)
                }
            }
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    func startRecording() async throws {
        guard !isRecording && !isTranscribing else { return }

        let granted = await requestMicrophonePermission()
        guard granted else {
            throw DictationError.microphonePermissionDenied
        }

        _ = try recorder.start { [weak self] level in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                self.audioLevel = (self.audioLevel * 0.6) + (level * 0.4)
            }
        }

        isRecording = true
        recordingSeconds = 0
        audioLevel = 0
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recordingSeconds += 1
            }
        }
    }

    func stopAndTranscribe(modelFileName: String, medicalPrompt: String) async throws -> String {
        timer?.invalidate()
        timer = nil
        isRecording = false
        audioLevel = 0

        guard let wavURL = recorder.stop() else {
            return ""
        }

        defer {
            try? FileManager.default.removeItem(at: wavURL)
        }

        isTranscribing = true
        defer { isTranscribing = false }

        let whisperBinary = try Self.findWhisperCLI()
        let modelURL = Self.modelsDirectory.appendingPathComponent(modelFileName)
        guard FileManager.default.fileExists(atPath: modelURL.path) else {
            throw DictationError.modelNotFound(modelURL.path)
        }

        return try await Task.detached(priority: .userInitiated) {
            try Self.runWhisperCLI(
                binaryPath: whisperBinary,
                modelPath: modelURL.path,
                wavPath: wavURL.path,
                prompt: medicalPrompt
            )
        }.value
    }

    func cancelRecording() {
        timer?.invalidate()
        timer = nil
        isRecording = false
        audioLevel = 0
        if let wavURL = recorder.stop() {
            try? FileManager.default.removeItem(at: wavURL)
        }
    }

    var formattedDuration: String {
        let mins = recordingSeconds / 60
        let secs = recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    nonisolated private static func findWhisperCLI() throws -> String {
        let candidates = [
            "/opt/homebrew/bin/whisper-cli",
            "/usr/local/bin/whisper-cli",
            "/opt/homebrew/bin/whisper-cpp"
        ]
        for path in candidates {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        throw DictationError.whisperNotFound
    }

    nonisolated private static func runWhisperCLI(
        binaryPath: String,
        modelPath: String,
        wavPath: String,
        prompt: String
    ) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binaryPath)
        process.arguments = [
            "-m", modelPath,
            "-f", wavPath,
            "-l", "en",
            "-np",
            "--no-timestamps",
            "--suppress-nst",
            "--carry-initial-prompt",
            "--prompt", prompt
        ]

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()
        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        let rawOutput = String(data: stdoutData, encoding: .utf8) ?? ""
        let stderrOutput = String(data: stderrData, encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            let trimmedErr = stderrOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            throw DictationError.transcriptionFailed(trimmedErr.isEmpty ? "Exit code \(process.terminationStatus)" : trimmedErr)
        }

        let cleaned = rawOutput
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("[BLANK_AUDIO]") && !$0.hasPrefix("read_audio_data:") }
            .joined(separator: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned
    }
}
