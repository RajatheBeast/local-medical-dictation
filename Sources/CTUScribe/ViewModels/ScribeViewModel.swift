import AppKit
import Foundation
import SwiftUI

enum OllamaConnectionState: Equatable {
    case checking
    case connected
    case disconnected(String)
}

@MainActor
final class ScribeViewModel: ObservableObject {
    @Published var inputText: String = ""
    @Published var outputText: String = ""
    @Published var availableModels: [OllamaModelInfo] = []
    @Published var connectionState: OllamaConnectionState = .checking
    @Published var isGenerating: Bool = false
    @Published var errorMessage: String?
    @Published var statusNote: String?
    @Published var copiedRecently: Bool = false
    @Published var generationStats: String?
    @Published var showingTemplateSheet: Bool = false

    let settings: ScribeSettings
    let dictation: DictationService
    private let ollama = OllamaClient()
    private var generationTask: Task<Void, Never>?

    init(settings: ScribeSettings, dictation: DictationService) {
        self.settings = settings
        self.dictation = dictation
    }

    func refreshOllama() async {
        connectionState = .checking
        do {
            let models = try await ollama.listModels(baseURL: settings.ollamaBaseURL)
            availableModels = models.sorted { $0.name < $1.name }
            connectionState = .connected
            if !models.isEmpty && !models.contains(where: { $0.name == settings.selectedModel }) {
                if let qwen = models.first(where: { $0.name.lowercased().contains("qwen3") }) {
                    settings.selectedModel = qwen.name
                } else {
                    settings.selectedModel = models[0].name
                }
            }
        } catch {
            connectionState = .disconnected(error.localizedDescription)
        }
    }

    func startLocalOllamaService() {
        Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/brew")
            process.arguments = ["services", "start", "ollama"]
            try? process.run()
            process.waitUntilExit()
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await self.refreshOllama()
        }
    }

    func toggleDictation() {
        errorMessage = nil
        if dictation.isRecording {
            Task {
                do {
                    let transcript = try await dictation.stopAndTranscribe(
                        modelFileName: settings.selectedWhisperModel,
                        medicalPrompt: settings.dictationPrompt
                    )
                    if !transcript.isEmpty {
                        if inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            inputText = transcript
                        } else {
                            let separator = inputText.hasSuffix("\n") ? "" : "\n\n"
                            inputText += separator + transcript
                        }
                        statusNote = "Dictation transcribed locally."
                    } else {
                        statusNote = "No speech detected in recording."
                    }
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        } else {
            Task {
                do {
                    try await dictation.startRecording()
                    statusNote = "Listening… speak naturally, then click Stop & Transcribe."
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func generateNote() {
        let trimmedInput = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedInput.isEmpty else {
            errorMessage = "Enter or dictate clinical notes on the left first."
            return
        }

        generationTask?.cancel()
        errorMessage = nil
        statusNote = nil
        generationStats = nil
        outputText = ""
        isGenerating = true

        let systemPrompt = DefaultTemplate.buildSystemPrompt(
            template: settings.customTemplate,
            attendingName: settings.attendingName,
            attemptImpressionAndPlan: settings.attemptImpressionAndPlan
        )
        let model = settings.selectedModel
        let baseURL = settings.ollamaBaseURL
        let temp = settings.temperature
        let startTime = Date()

        generationTask = Task {
            var rawBuffer = ""
            var finalEvalCount: Int?
            var finalEvalDurationNs: Int64?

            do {
                let stream = await ollama.streamNote(
                    baseURL: baseURL,
                    model: model,
                    systemPrompt: systemPrompt,
                    userDictation: trimmedInput,
                    temperature: temp
                )

                for try await update in stream {
                    if Task.isCancelled { break }
                    if !update.delta.isEmpty {
                        rawBuffer += update.delta
                        outputText = Self.stripThinkingTags(rawBuffer)
                    }
                    if update.done {
                        finalEvalCount = update.evalCount
                        finalEvalDurationNs = update.evalDurationNs
                    }
                }

                outputText = Self.stripThinkingTags(rawBuffer).trimmingCharacters(in: .whitespacesAndNewlines)

                let elapsed = Date().timeIntervalSince(startTime)
                if let count = finalEvalCount, let durationNs = finalEvalDurationNs, durationNs > 0 {
                    let tokPerSec = Double(count) / (Double(durationNs) / 1_000_000_000.0)
                    generationStats = String(format: "%.1fs · %.1f tok/s · %@", elapsed, tokPerSec, model)
                } else {
                    generationStats = String(format: "%.1fs · %@", elapsed, model)
                }
            } catch {
                if !Task.isCancelled {
                    errorMessage = error.localizedDescription
                }
            }

            isGenerating = false
        }
    }

    func stopGeneration() {
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
        statusNote = "Generation stopped."
    }

    func copyOutputToClipboard() {
        let trimmed = outputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(outputText, forType: .string)

        copiedRecently = true
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            copiedRecently = false
        }
    }

    func loadSampleCase() {
        inputText = DefaultTemplate.sampleDictation
        if settings.attendingName.isEmpty {
            settings.attendingName = "Smith"
        }
        statusNote = "Loaded synthetic CTU sample case."
        errorMessage = nil
    }

    func clearAll() {
        stopGeneration()
        if dictation.isRecording {
            dictation.cancelRecording()
        }
        inputText = ""
        outputText = ""
        errorMessage = nil
        statusNote = nil
        generationStats = nil
    }

    var inputWordCount: Int {
        inputText.split { $0.isWhitespace || $0.isNewline }.count
    }

    var outputWordCount: Int {
        outputText.split { $0.isWhitespace || $0.isNewline }.count
    }

    /// Defensively strips `<think>...</think>` blocks if a reasoning model emits them.
    private static func stripThinkingTags(_ text: String) -> String {
        guard text.contains("<think>") else { return text }
        var result = text
        while let start = result.range(of: "<think>") {
            if let end = result.range(of: "</think>", range: start.upperBound..<result.endIndex) {
                result.removeSubrange(start.lowerBound..<end.upperBound)
            } else {
                // Still inside an unfinished think block
                result.removeSubrange(start.lowerBound..<result.endIndex)
                break
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
