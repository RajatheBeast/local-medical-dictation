import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: ScribeViewModel
    @ObservedObject var settings: ScribeSettings
    @ObservedObject var dictation: DictationService
    @ObservedObject var history: HistoryStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            // IBM Carbon 48px Dark UI Shell Header
            ToolbarView(viewModel: viewModel, settings: settings, history: history)

            // Carbon Inline Error Notification Banner (left 3px Red 60 accent)
            if let error = viewModel.errorMessage {
                HStack(spacing: 10) {
                    Image(systemName: "xmark.octagon.fill")
                        .foregroundStyle(Carbon.red60)
                    Text(error)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Carbon.textPrimary(colorScheme))
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        viewModel.errorMessage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Carbon.textSecondary(colorScheme))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Carbon.red60.opacity(colorScheme == .dark ? 0.18 : 0.08))
                .overlay(alignment: .leading) {
                    Rectangle().fill(Carbon.red60).frame(width: 3)
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
                }
            }

            // Active Tab Content
            if viewModel.selectedTab == .scribe {
                scribeWorkspace
            } else {
                HistoryView(viewModel: viewModel, history: history)
            }
        }
        .frame(minWidth: 1000, minHeight: 680)
        .background(Carbon.canvas(colorScheme))
        .sheet(isPresented: $viewModel.showingTemplateSheet) {
            TemplateEditorSheet(settings: settings, dictation: dictation)
        }
        .task {
            await viewModel.refreshOllama()
        }
    }

    // MARK: - Scribe Tab Workspace

    private var scribeWorkspace: some View {
        VStack(spacing: 0) {
            // Carbon Sub-Header Action Bar (Mode Content Switcher + Attending + Local Dictation)
            carbonControlBar

            // Live Recording / Whisper Transcription Strip
            if dictation.isRecording || dictation.isTranscribing {
                recordingBanner
            }

            // Main Two-Pane Split Workspace
            HSplitView {
                leftInputPane
                    .frame(minWidth: 380, idealWidth: 530, maxWidth: .infinity, maxHeight: .infinity)

                rightOutputPane
                    .frame(minWidth: 440, idealWidth: 670, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    // MARK: - Carbon Control Bar (Content Switcher + Attending + Dictate)

    private var carbonControlBar: some View {
        HStack(spacing: 16) {
            // Carbon Content Switcher: Draft Impression & Plan vs Scribe Only
            HStack(spacing: 0) {
                contentSwitcherOption(
                    title: "Draft Impression & Plan",
                    isSelected: settings.attemptImpressionAndPlan
                ) {
                    settings.attemptImpressionAndPlan = true
                }

                contentSwitcherOption(
                    title: "Scribe Only",
                    isSelected: !settings.attemptImpressionAndPlan
                ) {
                    settings.attemptImpressionAndPlan = false
                }
            }
            .overlay(
                Rectangle()
                    .strokeBorder(Carbon.borderStrong(colorScheme), lineWidth: 1)
            )
            .help("Toggle between drafting structured IM Impression & Plan vs. scribing dictated issues only")

            Text(settings.attemptImpressionAndPlan
                 ? "Lists all issues + drafts etiology, status & inpatient plan"
                 : "Lists every dictated issue in point form without inventing plans")
                .font(.system(size: 12))
                .foregroundStyle(Carbon.textSecondary(colorScheme))
                .lineLimit(1)

            Spacer()

            // Carbon Bottom-Bordered Attending Field
            HStack(spacing: 6) {
                Text("ATTENDING")
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Carbon.textSecondary(colorScheme))

                HStack(spacing: 3) {
                    Text("Dr.")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Carbon.textSecondary(colorScheme))
                    TextField("Name", text: $settings.attendingName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .frame(width: 110)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(Carbon.layer02(colorScheme))
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Carbon.borderStrong(colorScheme)).frame(height: 1)
                }
            }

            // Local Whisper Dictate Action
            Button {
                viewModel.toggleDictation()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: dictation.isRecording ? "stop.fill" : (dictation.isTranscribing ? "waveform" : "mic.fill"))
                        .font(.system(size: 12, weight: .semibold))
                    Text(dictation.isRecording ? "Stop & Transcribe" : (dictation.isTranscribing ? "Transcribing…" : "Dictate"))
                }
            }
            .buttonStyle(CarbonButtonStyle(dictation.isRecording ? .danger : .secondary, compact: true))
            .disabled(dictation.isTranscribing || viewModel.isGenerating)
            .keyboardShortcut("d", modifiers: [.command, .shift])
            .help("Record clinical dictation locally with medical Whisper (⇧⌘D)")
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(Carbon.layer01(colorScheme))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
        }
    }

    private func contentSwitcherOption(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let activeBg = colorScheme == .dark ? Color(hex: 0xF4F4F4) : Color(hex: 0x161616)
        let activeFg = colorScheme == .dark ? Color(hex: 0x161616) : Color.white
        return Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? activeFg : Carbon.textPrimary(colorScheme))
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(isSelected ? activeBg : Carbon.layer01(colorScheme))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var recordingBanner: some View {
        HStack(spacing: 12) {
            if dictation.isRecording {
                Circle()
                    .fill(Carbon.red60)
                    .frame(width: 8, height: 8)
                Text("RECORDING \(dictation.formattedDuration)")
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .tracking(0.6)
                    .foregroundStyle(Carbon.red60)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Carbon.red60.opacity(0.18))
                        Rectangle()
                            .fill(Carbon.red60)
                            .frame(width: max(6, geo.size.width * CGFloat(dictation.audioLevel)))
                            .animation(.easeOut(duration: 0.08), value: dictation.audioLevel)
                    }
                }
                .frame(height: 5)

                Button("Cancel") {
                    dictation.cancelRecording()
                }
                .buttonStyle(CarbonButtonStyle(.ghost, compact: true))
            } else {
                ProgressView()
                    .controlSize(.small)
                Text("Transcribing locally with Whisper medical prompt…")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Carbon.textPrimary(colorScheme))
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 38)
        .background(dictation.isRecording
                    ? Carbon.red60.opacity(colorScheme == .dark ? 0.16 : 0.07)
                    : Carbon.blue60.opacity(colorScheme == .dark ? 0.16 : 0.07))
        .overlay(alignment: .leading) {
            Rectangle().fill(dictation.isRecording ? Carbon.red60 : Carbon.blue60).frame(width: 3)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
        }
    }

    // MARK: - Left Pane: Raw Dictation Input

    private var leftInputPane: some View {
        VStack(spacing: 0) {
            // Section Header
            HStack(spacing: 10) {
                CarbonEyebrow(text: "Raw Dictation Input")

                CarbonTag(text: "\(viewModel.inputWordCount) words", tone: .gray)

                if viewModel.currentHistoryID != nil {
                    CarbonTag(text: "In History", tone: .teal)
                }

                Spacer()

                Button("Sample Case") {
                    viewModel.loadSampleCase()
                }
                .buttonStyle(CarbonButtonStyle(.ghost, compact: true))
                .help("Load a synthetic de-identified CTU case")

                Button("Clear") {
                    viewModel.clearCurrentWorkspaceWithoutSaving()
                }
                .buttonStyle(CarbonButtonStyle(.ghost, compact: true))
                .disabled(viewModel.inputText.isEmpty && viewModel.outputText.isEmpty)
            }
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(Carbon.layer02(colorScheme))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
            }

            // Text Input Surface
            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.inputText)
                    .font(.system(size: 13.5))
                    .lineSpacing(4.5)
                    .padding(14)
                    .scrollContentBackground(.hidden)
                    .background(Carbon.layer01(colorScheme))

                if viewModel.inputText.isEmpty {
                    Text("Click 'Dictate' (⇧⌘D) to speak locally with medical Whisper, use macOS Dictation, or paste your clinical notes here.\n\nInclude ID details, PMHx, meds/allergies, social history, HPI, pertinent physical exam findings, key labs/imaging, and your issues.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Carbon.textPlaceholder(colorScheme))
                        .padding(.horizontal, 19)
                        .padding(.vertical, 22)
                        .allowsHitTesting(false)
                }
            }

            // Carbon Bottom Action Bar
            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    if let status = viewModel.statusNote {
                        Text(status)
                            .font(.system(size: 12))
                            .foregroundStyle(Carbon.textSecondary(colorScheme))
                            .lineLimit(1)
                    } else {
                        Text("⌘↩ to generate · ⌘N for new dictation")
                            .font(.system(size: 12))
                            .foregroundStyle(Carbon.textSecondary(colorScheme))
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)

                if viewModel.isGenerating {
                    Button {
                        viewModel.stopGeneration()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "stop.fill")
                            Text("Stop Generation")
                        }
                        .frame(minWidth: 160)
                    }
                    .buttonStyle(CarbonButtonStyle(.danger))
                } else {
                    Button {
                        viewModel.generateNote()
                    } label: {
                        HStack(spacing: 8) {
                            Text("Generate Note")
                            Image(systemName: "arrow.right")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .frame(minWidth: 160)
                    }
                    .buttonStyle(CarbonButtonStyle(.primary))
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || dictation.isRecording || dictation.isTranscribing)
                }
            }
            .frame(height: 44)
            .background(Carbon.layer02(colorScheme))
            .overlay(alignment: .top) {
                Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
            }
        }
        .overlay(alignment: .trailing) {
            Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(width: 1)
        }
    }

    // MARK: - Right Pane: Generated CTU Admission Note

    private var rightOutputPane: some View {
        VStack(spacing: 0) {
            // Section Header
            HStack(spacing: 10) {
                CarbonEyebrow(text: "CTU Admission Note")

                if viewModel.isGenerating {
                    ProgressView()
                        .controlSize(.small)
                    Text("Generating…")
                        .font(.system(size: 12))
                        .foregroundStyle(Carbon.blue60)
                } else if let stats = viewModel.generationStats {
                    CarbonTag(text: stats, tone: .gray)
                }

                Spacer()

                Button {
                    viewModel.copyOutputToClipboard()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.copiedRecently ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12, weight: .semibold))
                        Text(viewModel.copiedRecently ? "Copied to Clipboard" : "Copy Note")
                    }
                }
                .buttonStyle(CarbonButtonStyle(viewModel.copiedRecently ? .success : .primary, compact: true))
                .disabled(viewModel.outputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .help("Copy full note to clipboard for EMR paste (⇧⌘C)")
            }
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(Carbon.layer02(colorScheme))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
            }

            // Editable Generated Note Surface
            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.outputText)
                    .font(.system(size: 13, design: .monospaced))
                    .lineSpacing(4)
                    .padding(14)
                    .scrollContentBackground(.hidden)
                    .background(Carbon.layer01(colorScheme))

                if viewModel.outputText.isEmpty && !viewModel.isGenerating {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Generated CTU Admission Note")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Carbon.textSecondary(colorScheme))

                        VStack(alignment: .leading, spacing: 6) {
                            Text("• Always includes a clinical ID statement at the top.")
                            Text("• Includes only physical exam systems you actually dictated.")
                            Text("• Preserves EMR dot commands (,,meds, ,,mh_vitals, ,,all_labs24, ,,all_imaging48) cleanly.")
                            Text("• Every generated note is automatically saved to the History tab.")
                        }
                        .font(.system(size: 12.5))
                        .foregroundStyle(Carbon.textPlaceholder(colorScheme))
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 22)
                    .allowsHitTesting(false)
                }
            }

            // Carbon Footer Bar
            HStack {
                Text("\(viewModel.outputWordCount) words")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(Carbon.textSecondary(colorScheme))

                Spacer()

                Text("100% local · Review all clinical details before signing in EMR")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Carbon.textSecondary(colorScheme))
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background(Carbon.layer02(colorScheme))
            .overlay(alignment: .top) {
                Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
            }
        }
    }
}
