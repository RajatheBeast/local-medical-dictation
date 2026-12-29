import SwiftUI

/// IBM Carbon master-detail History view storing past local dictations and generated CTU notes.
struct HistoryView: View {
    @ObservedObject var viewModel: ScribeViewModel
    @ObservedObject var history: HistoryStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if history.entries.isEmpty {
            emptyState
        } else {
            HSplitView {
                historyListColumn
                    .frame(minWidth: 310, idealWidth: 370, maxWidth: 460, maxHeight: .infinity)

                historyDetailColumn
                    .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Carbon.canvas(colorScheme))
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(Carbon.textSecondary(colorScheme))

            Text("No saved dictations yet")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Carbon.textPrimary(colorScheme))

            Text("Generated CTU Admission Notes are saved automatically to your Mac's local History (never synced to the cloud).")
                .font(.system(size: 13))
                .foregroundStyle(Carbon.textSecondary(colorScheme))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            Button {
                viewModel.startNewDictation()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("Start New Dictation")
                }
            }
            .buttonStyle(CarbonButtonStyle(.primary))
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Carbon.canvas(colorScheme))
    }

    // MARK: - Left Column: Carbon Search + Structured History List

    private var historyListColumn: some View {
        VStack(spacing: 0) {
            // Header bar
            HStack(spacing: 8) {
                CarbonEyebrow(text: "Dictation History (\(viewModel.filteredHistory.count))")
                Spacer()

                if !history.entries.isEmpty {
                    Button("Clear All") {
                        viewModel.showingClearHistoryConfirm = true
                    }
                    .buttonStyle(CarbonButtonStyle(.ghost, compact: true))
                    .foregroundStyle(Carbon.red60)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background(Carbon.layer01(colorScheme))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
            }

            // Inline Carbon Danger Confirmation Bar (when Clear All is clicked)
            if viewModel.showingClearHistoryConfirm {
                HStack(spacing: 10) {
                    Text("Delete all \(history.entries.count) local entries?")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Carbon.textPrimary(colorScheme))
                    Spacer()
                    Button("Cancel") {
                        viewModel.showingClearHistoryConfirm = false
                    }
                    .buttonStyle(CarbonButtonStyle(.ghost, compact: true))
                    Button("Delete All") {
                        viewModel.clearAllHistory()
                    }
                    .buttonStyle(CarbonButtonStyle(.danger, compact: true))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Carbon.red60.opacity(colorScheme == .dark ? 0.18 : 0.10))
                .overlay(alignment: .leading) {
                    Rectangle().fill(Carbon.red60).frame(width: 3)
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
                }
            }

            // Carbon Search Input (bottom-bordered)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(Carbon.textSecondary(colorScheme))

                TextField("Search by ID, issue, attending, or text…", text: $viewModel.historySearchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))

                if !viewModel.historySearchQuery.isEmpty {
                    Button {
                        viewModel.historySearchQuery = ""
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Carbon.textSecondary(colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Carbon.layer02(colorScheme))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Carbon.borderStrong(colorScheme)).frame(height: 1)
            }

            // Scrollable Entry Rows
            ScrollView {
                LazyVStack(spacing: 0) {
                    if viewModel.filteredHistory.isEmpty {
                        Text("No matching dictations found.")
                            .font(.system(size: 13))
                            .foregroundStyle(Carbon.textSecondary(colorScheme))
                            .padding(.vertical, 32)
                    } else {
                        ForEach(viewModel.filteredHistory) { entry in
                            historyRow(entry)
                        }
                    }
                }
            }
            .background(Carbon.layer01(colorScheme))
        }
        .overlay(alignment: .trailing) {
            Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(width: 1)
        }
    }

    private func historyRow(_ entry: NoteHistoryEntry) -> some View {
        let isSelected = viewModel.selectedHistoryEntry?.id == entry.id
        return Button {
            viewModel.selectedHistoryID = entry.id
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Text(entry.title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(Carbon.textPrimary(colorScheme))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 4)

                    Text(entry.shortDate)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Carbon.textSecondary(colorScheme))
                }

                HStack(spacing: 6) {
                    CarbonTag(
                        text: entry.draftedImpressionAndPlan ? "A&P Draft" : "Scribe Only",
                        tone: entry.draftedImpressionAndPlan ? .blue : .gray
                    )

                    if !entry.attendingName.trimmingCharacters(in: .whitespaces).isEmpty {
                        CarbonTag(text: "Dr. \(entry.attendingName)", tone: .teal)
                    }

                    Spacer()

                    Text("\(entry.outputWordCount)w")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Carbon.textSecondary(colorScheme))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Carbon.layerSelected(colorScheme) : Carbon.layer01(colorScheme))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(isSelected ? Carbon.blue60 : Color.clear)
                    .frame(width: 3)
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Carbon.borderSubtle(colorScheme))
                    .frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Right Column: Carbon Detail Preview

    @ViewBuilder
    private var historyDetailColumn: some View {
        if let entry = viewModel.selectedHistoryEntry {
            VStack(spacing: 0) {
                // Detail Top Metadata & Action Bar
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Carbon.textPrimary(colorScheme))
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            Text(entry.formattedDate)
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(Carbon.textSecondary(colorScheme))

                            Text("·")
                                .foregroundStyle(Carbon.textSecondary(colorScheme))

                            Text(entry.modelUsed)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(Carbon.textSecondary(colorScheme))

                            if let stats = entry.generationStats {
                                Text("·")
                                    .foregroundStyle(Carbon.textSecondary(colorScheme))
                                Text(stats)
                                    .font(.system(size: 11.5).monospacedDigit())
                                    .foregroundStyle(Carbon.textSecondary(colorScheme))
                            }
                        }
                    }

                    Spacer()

                    Button {
                        viewModel.copyHistoryEntry(entry)
                    } label: {
                        let copied = viewModel.copiedHistoryID == entry.id
                        HStack(spacing: 6) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            Text(copied ? "Copied" : "Copy Note")
                        }
                    }
                    .buttonStyle(CarbonButtonStyle(viewModel.copiedHistoryID == entry.id ? .success : .tertiary, compact: true))

                    Button {
                        viewModel.openHistoryEntry(entry)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.left.square")
                            Text("Open in Scribe")
                        }
                    }
                    .buttonStyle(CarbonButtonStyle(.primary, compact: true))

                    Button {
                        viewModel.deleteHistoryEntry(entry)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(CarbonButtonStyle(.ghost, compact: true))
                    .foregroundStyle(Carbon.red60)
                    .help("Delete this entry from local history")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(Carbon.layer01(colorScheme))
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
                }

                // Carbon Line Tabs: Generated Note | Original Dictation
                HStack(spacing: 0) {
                    detailTabButton(title: "Generated CTU Note", index: 0)
                    detailTabButton(title: "Original Dictation", index: 1)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .background(Carbon.layer02(colorScheme))
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Carbon.borderSubtle(colorScheme)).frame(height: 1)
                }

                // Selectable Plain-Text Preview
                ScrollView {
                    let bodyText = viewModel.historyDetailMode == 0
                        ? (entry.outputText.isEmpty ? "(No generated note yet)" : entry.outputText)
                        : (entry.inputText.isEmpty ? "(No dictation text)" : entry.inputText)

                    Text(bodyText)
                        .font(viewModel.historyDetailMode == 0
                              ? .system(size: 13, design: .monospaced)
                              : .system(size: 13.5))
                        .lineSpacing(4)
                        .foregroundStyle(Carbon.textPrimary(colorScheme))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(20)
                }
                .background(Carbon.layer01(colorScheme))
            }
        } else {
            VStack {
                Text("Select a dictation from the list to inspect or reopen it.")
                    .font(.system(size: 13))
                    .foregroundStyle(Carbon.textSecondary(colorScheme))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Carbon.canvas(colorScheme))
        }
    }

    private func detailTabButton(title: String, index: Int) -> some View {
        let isActive = viewModel.historyDetailMode == index
        return Button {
            viewModel.historyDetailMode = index
        } label: {
            Text(title)
                .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                .foregroundStyle(isActive ? Carbon.textPrimary(colorScheme) : Carbon.textSecondary(colorScheme))
                .padding(.horizontal, 14)
                .frame(height: 38)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(isActive ? Carbon.blue60 : Color.clear)
                        .frame(height: 2)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
