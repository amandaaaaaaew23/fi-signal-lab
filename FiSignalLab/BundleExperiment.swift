import Foundation

/// Modul eksperimen CarrierSelector (v3).
///
/// Hipotesis yang dites: flag lokal carrier bundle (5G/VoWiFi/roaming)
/// ikut menghalangi registrasi line Google Fi yang SOS/No Service di
/// Indonesia, sehingga swap ke bundle Apple-signed lain yang kompatibel
/// mengubah hasil registrasi manual ke operator partner.
///
/// Ini EKSPERIMEN terukur, bukan janji berhasil: bundle tidak berisi izin
/// roaming sisi server (HLR). App hanya memandu langkah dan mencatat
/// hasil observasi pengguna; swap bundle sendiri dilakukan tool desktop
/// CarrierSelector lewat USB, bukan oleh app ini.
/// Sumber: https://github.com/carrierselector/CarrierSelector

/// Satu hasil tes registrasi per operator sesudah swap bundle.
struct BundleOperatorResult: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var operatorName: String
    var result: NetworkTestResult
    var durationSeconds: Int
    var note: String
}

/// Satu entri eksperimen swap bundle.
struct BundleExperiment: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var startedAt: Date
    var bundleBefore: String
    var bundleAfter: String
    var operatorResults: [BundleOperatorResult] = []
    var revertedAt: Date?
    var revertNote: String = ""
}

/// Draft eksperimen yang sedang berjalan (timer tes operator aktif).
struct BundleTestDraft: Codable, Equatable {
    var operatorName: String
    var startedAt: Date
}

/// Penyimpanan persisten modul eksperimen (UserDefaults, Codable JSON).
final class BundleExperimentStore: ObservableObject {
    @Published private(set) var experiments: [BundleExperiment] = []
    @Published private(set) var draft: BundleTestDraft?

    // Pre-flight tersimpan.
    @Published var iosVersion: String { didSet { savePreflight() } }
    @Published var carrierBundleBefore: String { didSet { savePreflight() } }
    @Published var apnBefore: String { didSet { savePreflight() } }
    @Published var lineStatusBefore: String { didSet { savePreflight() } }
    @Published var backupDone: Bool { didSet { savePreflight() } }
    @Published var usbReady: Bool { didSet { savePreflight() } }
    @Published var batteryOK: Bool { didSet { savePreflight() } }
    @Published var baselineDone: Bool { didSet { savePreflight() } }

    // Checklist revert tersimpan.
    @Published var revertResetDone: Bool { didSet { savePreflight() } }
    @Published var revertBundleVerified: Bool { didSet { savePreflight() } }
    @Published var revertAPNVerified: Bool { didSet { savePreflight() } }
    @Published var revertLineChecked: Bool { didSet { savePreflight() } }

    private let experimentsKey = "fisignallab.bundleExperiments.v3"
    private let draftKey = "fisignallab.bundleTestDraft.v3"
    private let preflightKey = "fisignallab.bundlePreflight.v3"

    private struct Preflight: Codable {
        var iosVersion = ""
        var carrierBundleBefore = ""
        var apnBefore = "h2g2"
        var lineStatusBefore = "SOS / No Service"
        var backupDone = false
        var usbReady = false
        var batteryOK = false
        var baselineDone = false
        var revertResetDone = false
        var revertBundleVerified = false
        var revertAPNVerified = false
        var revertLineChecked = false
    }

    init() {
        let defaults = UserDefaults.standard
        var pre = Preflight()
        if let data = defaults.data(forKey: preflightKey),
           let decoded = try? JSONDecoder().decode(Preflight.self, from: data) {
            pre = decoded
        }
        iosVersion = pre.iosVersion
        carrierBundleBefore = pre.carrierBundleBefore
        apnBefore = pre.apnBefore
        lineStatusBefore = pre.lineStatusBefore
        backupDone = pre.backupDone
        usbReady = pre.usbReady
        batteryOK = pre.batteryOK
        baselineDone = pre.baselineDone
        revertResetDone = pre.revertResetDone
        revertBundleVerified = pre.revertBundleVerified
        revertAPNVerified = pre.revertAPNVerified
        revertLineChecked = pre.revertLineChecked

        if let data = defaults.data(forKey: experimentsKey),
           let decoded = try? JSONDecoder().decode([BundleExperiment].self, from: data) {
            experiments = decoded.sorted { $0.startedAt > $1.startedAt }
        }
        if let data = defaults.data(forKey: draftKey),
           let decoded = try? JSONDecoder().decode(BundleTestDraft.self, from: data) {
            draft = decoded
        }
    }

    var preflightComplete: Bool {
        !iosVersion.trimmingCharacters(in: .whitespaces).isEmpty
            && !carrierBundleBefore.trimmingCharacters(in: .whitespaces).isEmpty
            && backupDone && usbReady && batteryOK && baselineDone
    }

    func startExperiment(bundleAfter: String) {
        let entry = BundleExperiment(
            startedAt: Date(),
            bundleBefore: carrierBundleBefore.trimmingCharacters(in: .whitespacesAndNewlines),
            bundleAfter: bundleAfter.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        experiments.insert(entry, at: 0)
        persistExperiments()
    }

    func startOperatorTest(operatorName: String) {
        draft = BundleTestDraft(operatorName: operatorName, startedAt: Date())
        persistDraft()
    }

    func cancelOperatorTest() {
        draft = nil
        persistDraft()
    }

    /// Selesaikan tes operator dan tempel hasilnya ke eksperimen terbaru.
    @discardableResult
    func finishOperatorTest(result: NetworkTestResult, note: String) -> BundleOperatorResult? {
        guard let draft, !experiments.isEmpty else { return nil }
        let entry = BundleOperatorResult(
            operatorName: draft.operatorName,
            result: result,
            durationSeconds: max(0, Int(Date().timeIntervalSince(draft.startedAt).rounded())),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        experiments[0].operatorResults.append(entry)
        self.draft = nil
        persistExperiments()
        persistDraft()
        return entry
    }

    func markReverted(note: String) {
        guard !experiments.isEmpty else { return }
        experiments[0].revertedAt = Date()
        experiments[0].revertNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        persistExperiments()
    }

    func delete(_ entry: BundleExperiment) {
        experiments.removeAll { $0.id == entry.id }
        persistExperiments()
    }

    private func savePreflight() {
        let pre = Preflight(
            iosVersion: iosVersion,
            carrierBundleBefore: carrierBundleBefore,
            apnBefore: apnBefore,
            lineStatusBefore: lineStatusBefore,
            backupDone: backupDone,
            usbReady: usbReady,
            batteryOK: batteryOK,
            baselineDone: baselineDone,
            revertResetDone: revertResetDone,
            revertBundleVerified: revertBundleVerified,
            revertAPNVerified: revertAPNVerified,
            revertLineChecked: revertLineChecked
        )
        if let data = try? JSONEncoder().encode(pre) {
            UserDefaults.standard.set(data, forKey: preflightKey)
        }
    }

    private func persistExperiments() {
        if let data = try? JSONEncoder().encode(experiments) {
            UserDefaults.standard.set(data, forKey: experimentsKey)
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
