import Foundation

/// Log sesi sederhana: timestamp refresh diagnosis + perubahan checklist.
/// Tersimpan di UserDefaults, bisa diekspor sebagai teks.
final class SessionLog: ObservableObject {
    @Published private(set) var entries: [String] = []

    private let defaultsKey = "fisignallab.sessionLog"
    private let maxEntries = 500

    init() {
        entries = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
    }

    func add(_ message: String) {
        let stamp = Self.formatter.string(from: Date())
        entries.append("[\(stamp)] \(message)")
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }

    func clear() {
        entries = []
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }

    var exportText: String {
        if entries.isEmpty { return "Log kosong." }
        return (["FiSignalLab — Log Sesi"] + entries).joined(separator: "\n")
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()
}
