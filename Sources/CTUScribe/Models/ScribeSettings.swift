import Foundation
import SwiftUI

@MainActor
final class ScribeSettings: ObservableObject {
    private enum Keys {
        static let selectedModel = "ctuscribe.selectedModel"
        static let attemptImpressionAndPlan = "ctuscribe.attemptImpressionAndPlan"
        static let attendingName = "ctuscribe.attendingName"
        static let customTemplate = "ctuscribe.customTemplate"
        static let templateVersion = "ctuscribe.templateVersion"
        static let dictationPrompt = "ctuscribe.dictationPrompt"
        static let ollamaBaseURL = "ctuscribe.ollamaBaseURL"
        static let selectedWhisperModel = "ctuscribe.selectedWhisperModel"
        static let temperature = "ctuscribe.temperature"
    }

    @Published var selectedModel: String {
        didSet { UserDefaults.standard.set(selectedModel, forKey: Keys.selectedModel) }
    }

    @Published var attemptImpressionAndPlan: Bool {
        didSet { UserDefaults.standard.set(attemptImpressionAndPlan, forKey: Keys.attemptImpressionAndPlan) }
    }

    @Published var attendingName: String {
        didSet { UserDefaults.standard.set(attendingName, forKey: Keys.attendingName) }
    }

    @Published var customTemplate: String {
        didSet {
            UserDefaults.standard.set(customTemplate, forKey: Keys.customTemplate)
            UserDefaults.standard.set(DefaultTemplate.templateVersion, forKey: Keys.templateVersion)
        }
    }

    @Published var dictationPrompt: String {
        didSet { UserDefaults.standard.set(dictationPrompt, forKey: Keys.dictationPrompt) }
    }

    @Published var ollamaBaseURL: String {
        didSet { UserDefaults.standard.set(ollamaBaseURL, forKey: Keys.ollamaBaseURL) }
    }

    @Published var selectedWhisperModel: String {
        didSet { UserDefaults.standard.set(selectedWhisperModel, forKey: Keys.selectedWhisperModel) }
    }

    @Published var temperature: Double {
        didSet { UserDefaults.standard.set(temperature, forKey: Keys.temperature) }
    }

    init() {
        let defaults = UserDefaults.standard
        self.selectedModel = defaults.string(forKey: Keys.selectedModel) ?? "qwen3:8b"
        self.attemptImpressionAndPlan = defaults.object(forKey: Keys.attemptImpressionAndPlan) as? Bool ?? true
        self.attendingName = defaults.string(forKey: Keys.attendingName) ?? ""

        let savedVersion = defaults.integer(forKey: Keys.templateVersion)
        if savedVersion < DefaultTemplate.templateVersion {
            self.customTemplate = DefaultTemplate.ctuAdmissionNote
            defaults.set(DefaultTemplate.ctuAdmissionNote, forKey: Keys.customTemplate)
            defaults.set(DefaultTemplate.templateVersion, forKey: Keys.templateVersion)
        } else {
            self.customTemplate = defaults.string(forKey: Keys.customTemplate) ?? DefaultTemplate.ctuAdmissionNote
        }

        self.dictationPrompt = defaults.string(forKey: Keys.dictationPrompt) ?? DefaultTemplate.medicalDictationPrompt
        self.ollamaBaseURL = defaults.string(forKey: Keys.ollamaBaseURL) ?? "http://127.0.0.1:11434"
        self.selectedWhisperModel = defaults.string(forKey: Keys.selectedWhisperModel) ?? "ggml-large-v3-turbo-q5_0.bin"
        let savedTemp = defaults.object(forKey: Keys.temperature) as? Double
        self.temperature = savedTemp ?? 0.2
    }

    func resetTemplateToDefault() {
        customTemplate = DefaultTemplate.ctuAdmissionNote
    }

    func resetDictationPromptToDefault() {
        dictationPrompt = DefaultTemplate.medicalDictationPrompt
    }
}
