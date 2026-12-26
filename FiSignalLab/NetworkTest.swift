import Foundation

/// Hasil satu tes Manual Network Selection, dicatat manual oleh pengguna
/// setelah mencoba memilih operator di Settings iOS.
/// App tidak bisa membaca hasil registrasi dari API publik — ini catatan
/// observasi pengguna, bukan data baseband.
enum NetworkTestResult: String, Codable, CaseIterable, Identifiable {
    case connected
    case sosRemains
    case noService
    case rejected
    case notListed

    var id: String { rawValue }

    var labelID: String {
        switch self {
        case .connected: return "Terhubung"
        case .sosRemains: return "SOS tetap"
        case .noService: return "No Service"
        case .rejected: return "Ditolak"
        case .notListed: return "Tidak muncul di daftar"
        }
    }

    var labelEN: String {
        switch self {
        case .connected: return "Connected"
        case .sosRemains: return "SOS remains"
        case .noService: return "No Service"
        case .rejected: return "Rejected (registration denied)"
        case .notListed: return "Not listed in network list"
        }
    }
}

/// Pilihan operator Indonesia untuk logger.
/// Partner roaming T-Mobile di Indonesia per 31 Oktober 2026:
/// Telkomsel, XL Axiata, Indosat Ooredoo. Tri dan Smartfren bukan partner
/// terdaftar — tetap bisa dites, tapi penolakan di sana tidak membuktikan
/// apa-apa soal izin roaming line.
struct OperatorOption: Identifiable, Hashable {
    let name: String
    let isListedPartner: Bool

    var id: String { name }

    static let indonesia: [OperatorOption] = [
        OperatorOption(name: "Telkomsel", isListedPartner: true),
        OperatorOption(name: "XL Axiata", isListedPartner: true),
        OperatorOption(name: "Indosat Ooredoo", isListedPartner: true),
        OperatorOption(name: "Tri", isListedPartner: false),
        OperatorOption(name: "Smartfren", isListedPartner: false)
    ]
}

/// Satu entri riwayat tes Manual Network Selection.
struct NetworkSelectionTest: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var operatorName: String
    var isListedPartner: Bool
    var startedAt: Date
    var endedAt: Date
    var result: NetworkTestResult
    var note: String

    var durationSeconds: Int {
        max(0, Int(endedAt.timeIntervalSince(startedAt).rounded()))
    }

    var durationText: String {
        Self.mmss(durationSeconds)
    }

    static func mmss(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

/// Draft tes yang sedang berjalan, disimpan agar timer tetap akurat
/// walau app pindah ke background saat pengguna membuka Settings,
/// dan tetap ada bila app tertutup di tengah tes.
struct NetworkTestDraft: Codable, Equatable {
    var operatorName: String
    var isListedPartner: Bool
    var startedAt: Date
    var note: String
}

/// Penyimpanan persisten riwayat tes (UserDefaults, Codable JSON).
final class NetworkTestStore: ObservableObject {
    @Published private(set) var tests: [NetworkSelectionTest] = []
    @Published private(set) var draft: NetworkTestDraft?

    private let testsKey = "fisignallab.networkTests.v2"
    private let draftKey = "fisignallab.networkTestDraft.v2"

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: testsKey),
           let decoded = try? JSONDecoder().decode([NetworkSelectionTest].self, from: data) {
            tests = decoded.sorted { $0.startedAt > $1.startedAt }
        }
        if let data = defaults.data(forKey: draftKey),
           let decoded = try? JSONDecoder().decode(NetworkTestDraft.self, from: data) {
            draft = decoded
        }
    }

    func startDraft(operatorName: String, isListedPartner: Bool) {
        draft = NetworkTestDraft(operatorName: operatorName,
                                 isListedPartner: isListedPartner,
                                 startedAt: Date(),
                                 note: "")
        persistDraft()
    }

    func updateDraftNote(_ note: String) {
        guard draft != nil else { return }
        draft?.note = note
        persistDraft()
    }

    func cancelDraft() {
        draft = nil
        persistDraft()
    }

    /// Selesaikan draft menjadi entri riwayat dengan hasil pilihan pengguna.
    @discardableResult
    func finishDraft(result: NetworkTestResult) -> NetworkSelectionTest? {
        guard let draft else { return nil }
        let entry = NetworkSelectionTest(
            operatorName: draft.operatorName,
            isListedPartner: draft.isListedPartner,
            startedAt: draft.startedAt,
            endedAt: Date(),
            result: result,
            note: draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        tests.insert(entry, at: 0)
        self.draft = nil
        persistTests()
        persistDraft()
        return entry
    }

    func delete(_ entry: NetworkSelectionTest) {
        tests.removeAll { $0.id == entry.id }
        persistTests()
    }

    func delete(atOffsets offsets: IndexSet) {
        let ids = offsets.map { tests[$0].id }
        tests.removeAll { ids.contains($0.id) }
        persistTests()
    }

    private func persistTests() {
        if let data = try? JSONEncoder().encode(tests) {
            UserDefaults.standard.set(data, forKey: testsKey)
        }
    }

    private func persistDraft() {
        let defaults = UserDefaults.standard
        if let draft, let data = try? JSONEncoder().encode(draft) {
            defaults.set(data, forKey: draftKey)
        } else {
            defaults.removeObject(forKey: draftKey)
        }
    }
}
