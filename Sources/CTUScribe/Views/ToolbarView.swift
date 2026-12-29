import SwiftUI

/// IBM Carbon UI Shell Header (48px dark bar, #161616) with navigation tabs, New Dictation action, and status controls.
struct ToolbarView: View {
    @ObservedObject var viewModel: ScribeViewModel
    @ObservedObject var settings: ScribeSettings
    @ObservedObject var history: HistoryStore

    var body: some View {
        HStack(spacing: 0) {
            // Carbon Brand Prefix + Product Name
            HStack(spacing: 8) {
                Image(systemName: "stethoscope")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Carbon.blue60)

                HStack(spacing: 4) {
                    Text("Local")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(Carbon.shellTextSecondary)
                    Text("Medical Dictation")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Carbon.shellText)
                }
            }
            .padding(.horizontal, 16)

            // 1px vertical Carbon shell divider
            Rectangle()
                .fill(Carbon.shellBorder)
                .frame(width: 1, height: 22)

            // Carbon UI Shell Navigation Tabs
            HStack(spacing: 0) {
                shellNavTab(title: "Scribe", tab: .scribe, badgeCount: nil)
                shellNavTab(title: "History", tab: .history, badgeCount: history.entries.isEmpty ? nil : history.entries.count)
            }
            .padding(.leading, 8)

            Spacer()

            // Model Selector (subtle Carbon shell style)
            HStack(spacing: 6) {
                Text("MODEL")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Carbon.shellTextSecondary)

                if viewModel.availableModels.isEmpty {
                    Text(settings.selectedModel)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Carbon.shellText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Carbon.shellHover)
                } else {
                    Picker("Model", selection: $settings.selectedModel) {
                        ForEach(viewModel.availableModels) { model in
                            Text("\(model.name) (\(model.formattedSize))")
                                .tag(model.name)
                        }
                    }
                    .labelsHidden()
                    .frame(minWidth: 140, maxWidth: 195)
                    .colorScheme(.dark)
                }
            }
            .padding(.trailing, 12)

            // Ollama Connection Status
            connectionIndicator
                .padding(.trailing, 12)

            // New Dictation Primary Shell Button
            Button {
                viewModel.startNewDictation()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("New Dictation")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Carbon.blue60)
            }
            .buttonStyle(.plain)
            .help("Save current note to History and start a new patient dictation (⌘N)")

            // Settings / Template Shell Icon Button
            Button {
                viewModel.showingTemplateSheet = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Carbon.shellText)
                    .frame(width: 48, height: 48)
                    .background(Carbon.shellBackground)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(Carbon.shellBorder)
                            .frame(width: 1)
                    }
            }
            .buttonStyle(.plain)
            .help("Template, Whisper & Ollama Settings (⌘,)")
        }
        .frame(height: 48)
        .background(Carbon.shellBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Carbon.shellBorder)
                .frame(height: 1)
        }
    }

    private func shellNavTab(title: String, tab: AppTab, badgeCount: Int?) -> some View {
        let isActive = viewModel.selectedTab == tab
        return Button {
            viewModel.selectedTab = tab
        } label: {
            HStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 13.5, weight: isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Carbon.shellText : Carbon.shellTextSecondary)

                if let count = badgeCount {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(isActive ? .white : Carbon.shellTextSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(isActive ? Carbon.blue60 : Carbon.shellActive)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(isActive ? Carbon.shellHover : Color.clear)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(isActive ? Carbon.blue60 : Color.clear)
                    .frame(height: 3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var connectionIndicator: some View {
        switch viewModel.connectionState {
        case .checking:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                    .colorScheme(.dark)
                Text("Checking")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Carbon.shellTextSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Carbon.shellHover)

        case .connected:
            Button {
                Task { await viewModel.refreshOllama() }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Carbon.green50)
                        .frame(width: 7, height: 7)
                    Text("Offline Ready")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Carbon.shellText)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Carbon.shellHover)
                .overlay(Rectangle().strokeBorder(Carbon.shellBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Local Ollama server connected on 127.0.0.1. Click to refresh models.")

        case .disconnected:
            Button {
                viewModel.startLocalOllamaService()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Carbon.yellow30)
                        .frame(width: 7, height: 7)
                    Text("Start Ollama")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Carbon.yellow30)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Carbon.shellHover)
                .overlay(Rectangle().strokeBorder(Carbon.yellow30.opacity(0.6), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Ollama is stopped. Click to start the local service.")
        }
    }
}
