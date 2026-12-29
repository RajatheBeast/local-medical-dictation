import AppKit
import SwiftUI

@main
struct CTUScribeApp: App {
    @StateObject private var settings: ScribeSettings
    @StateObject private var dictation: DictationService
    @StateObject private var history: HistoryStore
    @StateObject private var viewModel: ScribeViewModel

    init() {
        let settings = ScribeSettings()
        let dictation = DictationService()
        let history = HistoryStore()
        let viewModel = ScribeViewModel(settings: settings, dictation: dictation, history: history)
        _settings = StateObject(wrappedValue: settings)
        _dictation = StateObject(wrappedValue: dictation)
        _history = StateObject(wrappedValue: history)
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some Scene {
        WindowGroup("Local Medical Dictation") {
            ContentView(viewModel: viewModel, settings: settings, dictation: dictation, history: history)
                .onAppear {
                    NSApplication.shared.setActivationPolicy(.regular)
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 1280, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Dictation") {
                    viewModel.startNewDictation()
                }
                .keyboardShortcut("n", modifiers: [.command])
            }
            CommandMenu("Scribe") {
                Button("New Dictation") {
                    viewModel.startNewDictation()
                }
                .keyboardShortcut("n", modifiers: [.command])

                Button("Generate CTU Note") {
                    viewModel.generateNote()
                }
                .keyboardShortcut(.return, modifiers: [.command])

                Button("Toggle Voice Dictation") {
                    viewModel.toggleDictation()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])

                Button("Copy Generated Note") {
                    viewModel.copyOutputToClipboard()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Divider()

                Button("Scribe Workspace") {
                    viewModel.selectedTab = .scribe
                }
                .keyboardShortcut("1", modifiers: [.command])

                Button("Dictation History") {
                    viewModel.selectedTab = .history
                }
                .keyboardShortcut("2", modifiers: [.command])

                Divider()

                Toggle("Draft Impression & Plan", isOn: $settings.attemptImpressionAndPlan)

                Button("Template & Engine Settings…") {
                    viewModel.showingTemplateSheet = true
                }
                .keyboardShortcut(",", modifiers: [.command])
            }
        }
    }
}
