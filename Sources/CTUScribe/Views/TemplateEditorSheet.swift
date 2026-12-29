import SwiftUI

@MainActor
private final class TemplateTabState: ObservableObject {
    @Published var selectedTab: Int = 0
}

struct TemplateEditorSheet: View {
    @ObservedObject var settings: ScribeSettings
    @ObservedObject var dictation: DictationService
    @Environment(\.dismiss) private var dismiss

    @StateObject private var tabState = TemplateTabState()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Template & Local Engine Settings")
                    .font(.headline)
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.cancelAction)
            }
            .padding(16)

            Divider()

            Picker("", selection: $tabState.selectedTab) {
                Text("CTU Note Template").tag(0)
                Text("Dictation & Whisper").tag(1)
                Text("Ollama Server").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Group {
                if tabState.selectedTab == 0 {
                    templateTab
                } else if tabState.selectedTab == 1 {
                    dictationTab
                } else {
                    serverTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 720, height: 560)
    }

    private var templateTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Use `{{ATTENDING}}` where you want the Attending field inserted.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Reset to Default CTU Template") {
                    settings.resetTemplateToDefault()
                }
                .controlSize(.small)
            }

            TextEditor(text: $settings.customTemplate)
                .font(.system(size: 12.5, design: .monospaced))
                .padding(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                )
        }
        .padding(16)
    }

    private var dictationTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Whisper Speech Model:")
                    .font(.subheadline.weight(.medium))

                if dictation.availableWhisperModels.isEmpty {
                    Text(settings.selectedWhisperModel)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Whisper Model", selection: $settings.selectedWhisperModel) {
                        ForEach(dictation.availableWhisperModels, id: \.self) { file in
                            Text(file).tag(file)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 320)
                }

                Button("Refresh") {
                    dictation.refreshAvailableModels()
                }
                .controlSize(.small)
            }

            Text("Models folder: \(DictationService.modelsDirectory.path)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            Divider()

            HStack {
                Text("Medical Vocabulary Prompt (biases Whisper toward IM terminology):")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button("Reset Vocabulary") {
                    settings.resetDictationPromptToDefault()
                }
                .controlSize(.small)
            }

            TextEditor(text: $settings.dictationPrompt)
                .font(.system(size: 12.5))
                .padding(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                )
        }
        .padding(16)
    }

    private var serverTab: some View {
        Form {
            TextField("Ollama Base URL", text: $settings.ollamaBaseURL)
                .textFieldStyle(.roundedBorder)

            HStack {
                Text("Temperature: \(String(format: "%.2f", settings.temperature))")
                Slider(value: $settings.temperature, in: 0.0...0.6, step: 0.05)
            }
            Text("Lower temperature (0.1–0.25) gives the most faithful, deterministic medical notes with minimal hallucination.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .padding(12)
    }
}
