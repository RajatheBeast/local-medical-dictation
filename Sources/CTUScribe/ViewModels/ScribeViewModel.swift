import AppKit
import Foundation
import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case scribe = "Scribe"
    case history = "History"

    var id: String { rawValue }
}

enum OllamaConnectionState: Equatable {
    case checking
    case connected
    case disconnected(String)
}

@MainActor
final class ScribeViewModel: ObservableObject {
    @Published var selectedTab: AppTab = .scribe
    @Published var inputText: String = ""
    @Published var outputText: String = ""
    @Published var currentHistoryID: UUID?
    @Published var availableModels: [OllamaModelInfo] = []
    @Published var connectionState: OllamaConnectionState = .checking
    @Published var isGenerating: Bool = false
    @Published var errorMessage: String?
    @Published var statusNote: String?
    @Published var copiedRecently: Bool = false
    @Published var generationStats: String?
    @Published var showingTemplateSheet: Bool = false

    // History tab UI state (kept on ViewModel to avoid @State macro issues on CLT builds)
    @Published var historySearchQuery: String = ""
    @Published var selectedHistoryID: UUID?
    @Published var historyDetailMode: Int = 0 // 0 = Generated Note, 1 = Original Dictation
    @Published var copiedHistoryID: UUID?
    @Published var showingClearHistoryConfirm: Bool = false

    let settings: ScribeSettings
    let dictation: DictationService
    let history: HistoryStore
    private let ollama = OllamaClient()
    private var generationTask: Task<Void, Never>?

    init(settings: ScribeSettings, dictation: DictationService, history: HistoryStore) {
        self.settings = settings
        self.dictation = dictation
        self.history = history
        self.selectedHistoryID = history.entries.first?.id
    }

    var filteredHistory: [NoteHistoryEntry] {
        let query = historySearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return history.entries }
        return history.entries.filter { entry in
            entry.title.lowercased().contains(query)
                || entry.attendingName.lowercased().contains(query)
                || entry.inputText.lowercased().contains(query)
                || entry.outputText.lowercased().contains(query)
                || entry.modelUsed.lowercased().contains(query)
        }
    }

    var selectedHistoryEntry: NoteHistoryEntry? {
        if let id = selectedHistoryID, let match = filteredHistory.first(where: { $0.id == id }) {
            return match
        }
        return filteredHistory.first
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
            selectedTab = .scribe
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
        let draftedAP = settings.attemptImpressionAndPlan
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

                if !outputText.isEmpty {
                    saveCurrentToHistory(modelOverride: model, draftedOverride: draftedAP)
                    statusNote = "Saved to History."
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

    /// Saves the current dictation/note into local History (if non-empty).
    func saveCurrentToHistory(modelOverride: String? = nil, draftedOverride: Bool? = nil) {
        let trimmedIn = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedOut = outputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedIn.isEmpty || !trimmedOut.isEmpty else { return }

        let now = Date()
        let entryID = currentHistoryID ?? UUID()
        let existingCreated = history.entries.first(where: { $0.id == entryID })?.createdAt ?? now

        let entry = NoteHistoryEntry(
            id: entryID,
            createdAt: existingCreated,
            updatedAt: now,
            title: NoteHistoryEntry.deriveTitle(outputText: trimmedOut, inputText: trimmedIn),
            attendingName: settings.attendingName,
            inputText: inputText,
            outputText: outputText,
            modelUsed: modelOverride ?? settings.selectedModel,
            draftedImpressionAndPlan: draftedOverride ?? settings.attemptImpressionAndPlan,
            generationStats: generationStats
        )

        currentHistoryID = entryID
        history.upsert(entry)
        selectedHistoryID = entryID
    }

    /// Saves any active note to History and resets the workspace for a brand-new patient dictation.
    func startNewDictation() {
        if isGenerating {
            stopGeneration()
        }
        if dictation.isRecording {
            dictation.cancelRecording()
        }

        let hadContent = !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !outputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hadContent {
            saveCurrentToHistory()
        }

        currentHistoryID = nil
        inputText = ""
        outputText = ""
        errorMessage = nil
        generationStats = nil
        selectedTab = .scribe
        statusNote = hadContent ? "Previous note saved to History · Ready for new dictation." : "Ready for new dictation."
    }

    /// Loads a historical entry back into the Scribe editor.
    func openHistoryEntry(_ entry: NoteHistoryEntry) {
        if isGenerating { stopGeneration() }
        if dictation.isRecording { dictation.cancelRecording() }

        // Save current note first if switching away from another entry
        if currentHistoryID != entry.id {
            saveCurrentToHistory()
        }

        currentHistoryID = entry.id
        inputText = entry.inputText
        outputText = entry.outputText
        settings.attendingName = entry.attendingName
        generationStats = entry.generationStats
        errorMessage = nil
        statusNote = "Loaded from History (\(entry.shortDate))."
        selectedTab = .scribe
    }

    func deleteHistoryEntry(_ entry: NoteHistoryEntry) {
        if currentHistoryID == entry.id {
            currentHistoryID = nil
        }
        history.delete(id: entry.id)
        if selectedHistoryID == entry.id {
            selectedHistoryID = filteredHistory.first?.id
        }
    }

    func clearAllHistory() {
        history.clearAll()
        currentHistoryID = nil
        selectedHistoryID = nil
        showingClearHistoryConfirm = false
    }

    func copyOutputToClipboard() {
        let trimmed = outputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Also persist any manual right-pane edits when copying
        saveCurrentToHistory()

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(outputText, forType: .string)

        copiedRecently = true
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            copiedRecently = false
        }
    }

    func copyHistoryEntry(_ entry: NoteHistoryEntry) {
        let text = entry.outputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? entry.inputText
            : entry.outputText
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        copiedHistoryID = entry.id
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if copiedHistoryID == entry.id {
                copiedHistoryID = nil
            }
        }
    }

    func loadSampleCase() {
        startNewDictation()
        inputText = DefaultTemplate.sampleDictation
        if settings.attendingName.isEmpty {
            settings.attendingName = "Smith"
        }
        statusNote = "Loaded synthetic CTU sample case."
        errorMessage = nil
    }

    func clearCurrentWorkspaceWithoutSaving() {
        stopGeneration()
        if dictation.isRecording {
            dictation.cancelRecording()
        }
        currentHistoryID = nil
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
                result.removeSubrange(start.lowerBound..<result.endIndex)
                break
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
