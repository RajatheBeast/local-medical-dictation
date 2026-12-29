import SwiftUI

@MainActor
private final class TemplateTabState: ObservableObject {
    @Published var selectedTab: Int = 0
}

struct TemplateEditorSheet: View {
    @ObservedObject var settings: ScribeSettings
    @ObservedObject var dictation: DictationService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @StateObject private var tabState = TemplateTabState()

    var body: some View {
        VStack(spacing: 0) {
            // Carbon Dark Modal Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("TEMPLATE & LOCAL ENGINE SETTINGS")
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Carbon.shellTextSecondary)
                    Text("Local Medical Dictation")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Carbon.shellText)
                }
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(CarbonButtonStyle(.primary, compact: true))
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Carbon.shellBackground)

            // Carbon Line Tabs
            HStack(spacing: 0) {
                sheetTab(title: "CTU Note Template", index: 0)
                sheetTab(title: "Whisper Dictation", index: 1)
                sheetTab(title: "Ollama Server", index: 2)
                Spacer()
            }
            .padding(.horizontal, 16)
            .background(Carbon.layer02(colorScheme))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
            }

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
            .background(Carbon.layer01(colorScheme))
        }
        .frame(width: 740, height: 580)
    }

    private func sheetTab(title: String, index: Int) -> some View {
        let isActive = tabState.selectedTab == index
        return Button {
            tabState.selectedTab = index
        } label: {
            Text(title)
                .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                .foregroundStyle(isActive ? Carbon.textPrimary(colorScheme) : Carbon.textSecondary(colorScheme))
                .padding(.horizontal, 14)
                .frame(height: 40)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(isActive ? Carbon.blue60 : Color.clear).frame(height: 2)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var templateTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Use `{{ATTENDING}}` where you want the Attending name inserted.")
                    .font(.system(size: 12))
                    .foregroundStyle(Carbon.textSecondary(colorScheme))
                Spacer()
                Button("Reset to Default") {
                    settings.resetTemplateToDefault()
                }
                .buttonStyle(CarbonButtonStyle(.tertiary, compact: true))
            }

            TextEditor(text: $settings.customTemplate)
                .font(.system(size: 12.5, design: .monospaced))
                .padding(10)
                .scrollContentBackground(.hidden)
                .background(Carbon.layer02(colorScheme))
                .overlay(
                    Rectangle()
                        .strokeBorder(Carbon.borderSubtle(colorScheme), lineWidth: 1)
                )
        }
        .padding(20)
    }

    private var dictationTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                CarbonEyebrow(text: "Whisper Speech Model")

                Spacer()

                if dictation.availableWhisperModels.isEmpty {
                    Text(settings.selectedWhisperModel)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Carbon.textSecondary(colorScheme))
                } else {
                    Picker("Whisper Model", selection: $settings.selectedWhisperModel) {
                        ForEach(dictation.availableWhisperModels, id: \.self) { file in
                            Text(file).tag(file)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 300)
                }

                Button("Refresh") {
                    dictation.refreshAvailableModels()
                }
                .buttonStyle(CarbonButtonStyle(.tertiary, compact: true))
            }

            Text("Models folder: \(DictationService.modelsDirectory.path)")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(Carbon.textSecondary(colorScheme))
                .textSelection(.enabled)

            Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)

            HStack {
                CarbonEyebrow(text: "Medical Vocabulary Prompt")
                Spacer()
                Button("Reset Vocabulary") {
                    settings.resetDictationPromptToDefault()
                }
                .buttonStyle(CarbonButtonStyle(.tertiary, compact: true))
            }

            TextEditor(text: $settings.dictationPrompt)
                .font(.system(size: 12.5))
                .padding(10)
                .scrollContentBackground(.hidden)
                .background(Carbon.layer02(colorScheme))
                .overlay(
                    Rectangle()
                        .strokeBorder(Carbon.borderSubtle(colorScheme), lineWidth: 1)
                )
        }
        .padding(20)
    }

    private var serverTab: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                CarbonEyebrow(text: "Ollama Base URL")
                TextField("http://127.0.0.1:11434", text: $settings.ollamaBaseURL)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(Carbon.layer02(colorScheme))
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Carbon.borderStrong(colorScheme)).frame(height: 1)
                    }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    CarbonEyebrow(text: "Sampling Temperature")
                    Spacer()
                    Text(String(format: "%.2f", settings.temperature))
                        .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Carbon.textPrimary(colorScheme))
                }
                Slider(value: $settings.temperature, in: 0.0...0.6, step: 0.05)
                    .tint(Carbon.blue60)

                Text("Lower temperature (0.10–0.25) gives the most faithful, deterministic medical documentation with minimal hallucination.")
                    .font(.system(size: 12))
                    .foregroundStyle(Carbon.textSecondary(colorScheme))
            }

            Spacer()
        }
        .padding(20)
    }
}
