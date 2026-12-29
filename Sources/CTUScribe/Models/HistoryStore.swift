import Foundation

struct NoteHistoryEntry: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var createdAt: Date
    var updatedAt: Date
    var title: String
    var attendingName: String
    var inputText: String
    var outputText: String
    var modelUsed: String
    var draftedImpressionAndPlan: Bool
    var generationStats: String?

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: updatedAt)
    }

    var shortDate: String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        if calendar.isDateInToday(updatedAt) {
            formatter.dateFormat = "'Today' HH:mm"
        } else if calendar.isDateInYesterday(updatedAt) {
            formatter.dateFormat = "'Yesterday' HH:mm"
        } else {
            formatter.dateFormat = "MMM d, HH:mm"
        }
        return formatter.string(from: updatedAt)
    }

    var outputWordCount: Int {
        outputText.split { $0.isWhitespace || $0.isNewline }.count
    }

    static func deriveTitle(outputText: String, inputText: String) -> String {
        // Prefer the ID: line from the generated note
        for line in outputText.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("ID:") {
                let value = trimmed.dropFirst(3).trimmingCharacters(in: .whitespaces)
                if !value.isEmpty {
                    return truncate(value, maxLength: 88)
                }
            }
        }
        // Fallback to first non-empty line of dictation
        for line in inputText.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                return truncate(trimmed, maxLength: 88)
            }
        }
        return "Untitled Dictation"
    }

    private static func truncate(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxLength)
        return String(text[..<idx]).trimmingCharacters(in: .whitespaces) + "…"
    }
}

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var entries: [NoteHistoryEntry] = []

    private let fileURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("CTUScribe", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("history.json")
        load()
    }

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            entries = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode([NoteHistoryEntry].self, from: data)
            entries = decoded.sorted { $0.updatedAt > $1.updatedAt }
        } catch {
            entries = []
        }
    }

    func upsert(_ entry: NoteHistoryEntry) {
        if let idx = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[idx] = entry
        } else {
            entries.insert(entry, at: 0)
        }
        entries.sort { $0.updatedAt > $1.updatedAt }
        save()
    }

    func delete(id: UUID) {
        entries.removeAll { $0.id == id }
        save()
    }

    func clearAll() {
        entries.removeAll()
        save()
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(entries)
            try data.write(to: fileURL, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        } catch {
            // Silently ignore persistence errors so dictation workflow is never interrupted
        }
    }
}
