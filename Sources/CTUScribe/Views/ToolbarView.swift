import SwiftUI

struct ToolbarView: View {
    @ObservedObject var viewModel: ScribeViewModel
    @ObservedObject var settings: ScribeSettings

    var body: some View {
        HStack(spacing: 14) {
            // App Brand & Local Privacy Pill
            HStack(spacing: 8) {
                Image(systemName: "stethoscope")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.accentColor.gradient)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text("Local Medical Dictation")
                        .font(.headline)
                    Text("100% Local · Offline")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()
                .frame(height: 24)

            // Prominent Mode Toggle: Scribe Only vs Draft Impression & Plan
            HStack(spacing: 8) {
                Toggle(isOn: $settings.attemptImpressionAndPlan) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Draft Impression & Plan")
                            .font(.subheadline.weight(.medium))
                        Text(settings.attemptImpressionAndPlan
                             ? "Lists all issues + drafts etiology, status & plan"
                             : "Scribe only — lists dictated issues without adding plan")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(settings.attemptImpressionAndPlan
                          ? Color.accentColor.opacity(0.10)
                          : Color.secondary.opacity(0.08))
            )

            Spacer()

            // Model Picker
            HStack(spacing: 6) {
                Text("Model:")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if viewModel.availableModels.isEmpty {
                    Text(settings.selectedModel)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Model", selection: $settings.selectedModel) {
                        ForEach(viewModel.availableModels) { model in
                            Text("\(model.name) (\(model.formattedSize))")
                                .tag(model.name)
                        }
                    }
                    .labelsHidden()
                    .frame(minWidth: 150, maxWidth: 210)
                }
            }

            // Ollama Status Indicator
            connectionBadge

            // Template & Settings Sheet Button
            Button {
                viewModel.showingTemplateSheet = true
            } label: {
                Label("Template", systemImage: "doc.text.magnifyingglass")
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    @ViewBuilder
    private var connectionBadge: some View {
        switch viewModel.connectionState {
        case .checking:
            HStack(spacing: 5) {
                ProgressView()
                    .controlSize(.mini)
                Text("Checking…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))

        case .connected:
            Button {
                Task { await viewModel.refreshOllama() }
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(.green)
                        .frame(width: 7, height: 7)
                    Text("Ollama Ready")
                        .font(.caption.weight(.medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.green.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .help("Local Ollama server connected. Click to refresh models.")

        case .disconnected:
            Button {
                viewModel.startLocalOllamaService()
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(.orange)
                        .frame(width: 7, height: 7)
                    Text("Start Ollama")
                        .font(.caption.weight(.medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.orange.opacity(0.16)))
            }
            .buttonStyle(.plain)
            .help("Ollama is not running. Click to start the local Ollama service.")
        }
    }
}
