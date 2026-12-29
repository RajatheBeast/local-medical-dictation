import AppKit
import SwiftUI

@main
struct CTUScribeApp: App {
    @StateObject private var settings: ScribeSettings
    @StateObject private var dictation: DictationService
    @StateObject private var viewModel: ScribeViewModel

    init() {
        let settings = ScribeSettings()
        let dictation = DictationService()
        let viewModel = ScribeViewModel(settings: settings, dictation: dictation)
        _settings = StateObject(wrappedValue: settings)
        _dictation = StateObject(wrappedValue: dictation)
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some Scene {
        WindowGroup("Local Medical Dictation") {
            ContentView(viewModel: viewModel, settings: settings, dictation: dictation)
                .onAppear {
                    NSApplication.shared.setActivationPolicy(.regular)
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 1220, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New / Clear Note") {
                    viewModel.clearAll()
                }
                .keyboardShortcut("n", modifiers: [.command])
            }
            CommandMenu("Scribe") {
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

                Toggle("Draft Impression & Plan", isOn: $settings.attemptImpressionAndPlan)

                Button("Edit Template & Settings…") {
                    viewModel.showingTemplateSheet = true
                }
                .keyboardShortcut(",", modifiers: [.command])
            }
        }
    }
}
