import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: ScribeViewModel
    @ObservedObject var settings: ScribeSettings
    @ObservedObject var dictation: DictationService

    var body: some View {
        VStack(spacing: 0) {
            ToolbarView(viewModel: viewModel, settings: settings)

            Divider()

            // Optional Error / Status Banner
            if let error = viewModel.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text(error)
                        .font(.callout)
                        .textSelection(.enabled)
                    Spacer()
                    Button("Dismiss") {
                        viewModel.errorMessage = nil
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.10))
                Divider()
            }

            // Main Two-Pane Scribe Workspace
            HSplitView {
                leftInputPane
                    .frame(minWidth: 380, idealWidth: 520, maxWidth: .infinity, maxHeight: .infinity)

                rightOutputPane
                    .frame(minWidth: 420, idealWidth: 640, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 960, minHeight: 660)
        .sheet(isPresented: $viewModel.showingTemplateSheet) {
            TemplateEditorSheet(settings: settings, dictation: dictation)
        }
        .task {
            await viewModel.refreshOllama()
        }
    }

    // MARK: - Left Pane: Raw Dictation Input

    private var leftInputPane: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                Label("Dictation Input", systemImage: "mic.badge.plus")
                    .font(.subheadline.weight(.semibold))

                Spacer()

                // Attending quick field
                HStack(spacing: 4) {
                    Text("Dr.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Attending", text: $settings.attendingName)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                        .frame(width: 110)
                        .help("Inserted into sign-off: P Choudhary IM R1 for Dr. ...")
                }

                // Local Whisper Voice Dictation Button
                dictationButton
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor))

            // Active Recording Waveform / Transcribing Strip
            if dictation.isRecording || dictation.isTranscribing {
                HStack(spacing: 10) {
                    if dictation.isRecording {
                        Circle()
                            .fill(.red)
                            .frame(width: 8, height: 8)
                        Text("Recording \(dictation.formattedDuration)")
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.red)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.red.opacity(0.15))
                                Capsule()
                                    .fill(Color.red)
                                    .frame(width: max(6, geo.size.width * CGFloat(dictation.audioLevel)))
                                    .animation(.easeOut(duration: 0.08), value: dictation.audioLevel)
                            }
                        }
                        .frame(height: 6)

                        Button("Cancel") {
                            dictation.cancelRecording()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                        Text("Transcribing locally with Whisper medical prompt…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(dictation.isRecording ? Color.red.opacity(0.07) : Color.accentColor.opacity(0.07))
            }

            Divider()

            // Main Left Text Box
            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.inputText)
                    .font(.system(size: 13.5, design: .default))
                    .lineSpacing(4)
                    .padding(10)
                    .scrollContentBackground(.hidden)
                    .background(Color(nsColor: .textBackgroundColor))

                if viewModel.inputText.isEmpty {
                    Text("Click 'Dictate' (⇧⌘D) to speak locally with medical Whisper, use macOS Dictation, or paste your rough clinical notes here…\n\nInclude ID, PMHx, meds/allergies, social hx, HPI, pertinent exam findings, labs/imaging, and your issues.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 18)
                        .allowsHitTesting(false)
                }
            }

            Divider()

            // Footer Bar
            HStack(spacing: 10) {
                Text("\(viewModel.inputWordCount) words")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let status = viewModel.statusNote {
                    Text("· \(status)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button("Sample Case") {
                    viewModel.loadSampleCase()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Load a de-identified synthetic CTU admission dictation to test the app")

                Button("Clear") {
                    viewModel.clearAll()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.inputText.isEmpty && viewModel.outputText.isEmpty)

                if viewModel.isGenerating {
                    Button(role: .destructive) {
                        viewModel.stopGeneration()
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.regular)
                } else {
                    Button {
                        viewModel.generateNote()
                    } label: {
                        Label("Generate Note", systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || dictation.isRecording || dictation.isTranscribing)
                    .help("Generate CTU Admission Note (⌘↩)")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor))
        }
    }

    private var dictationButton: some View {
        Button {
            viewModel.toggleDictation()
        } label: {
            if dictation.isRecording {
                Label("Stop & Transcribe", systemImage: "stop.circle.fill")
            } else if dictation.isTranscribing {
                Label("Transcribing…", systemImage: "waveform")
            } else {
                Label("Dictate", systemImage: "mic.fill")
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(dictation.isRecording ? .red : .accentColor)
        .controlSize(.small)
        .disabled(dictation.isTranscribing || viewModel.isGenerating)
        .keyboardShortcut("d", modifiers: [.command, .shift])
        .help("Start or stop local Whisper medical dictation (⇧⌘D)")
    }

    // MARK: - Right Pane: Generated CTU Note Output

    private var rightOutputPane: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                Label("CTU Admission Note", systemImage: "doc.plaintext")
                    .font(.subheadline.weight(.semibold))

                if viewModel.isGenerating {
                    ProgressView()
                        .controlSize(.small)
                    Text("Writing note…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if let stats = viewModel.generationStats {
                    Text(stats)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    viewModel.copyOutputToClipboard()
                } label: {
                    if viewModel.copiedRecently {
                        Label("Copied!", systemImage: "checkmark.circle.fill")
                    } else {
                        Label("Copy Note", systemImage: "doc.on.doc")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(viewModel.copiedRecently ? .green : .accentColor)
                .controlSize(.small)
                .disabled(viewModel.outputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .help("Copy full note to clipboard for EMR paste (⇧⌘C)")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            // Main Right Editable Text Box
            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.outputText)
                    .font(.system(size: 13.5, design: .monospaced))
                    .lineSpacing(3.5)
                    .padding(10)
                    .scrollContentBackground(.hidden)
                    .background(Color(nsColor: .textBackgroundColor))

                if viewModel.outputText.isEmpty && !viewModel.isGenerating {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your organized CTU Admission Note will stream here.")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(.tertiary)
                        Text("• EMR smartphrases (,,meds, ,,mh_vitals, ,,all_labs24, [Home Medications]) are preserved automatically.\n• You can edit directly here before clicking Copy Note (⇧⌘C).\n• Always review generated clinical text before signing in your EMR.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                    .allowsHitTesting(false)
                }
            }

            Divider()

            // Footer Bar
            HStack {
                Text("\(viewModel.outputWordCount) words")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("Review all clinical details before signing in EMR.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor))
        }
    }
}
