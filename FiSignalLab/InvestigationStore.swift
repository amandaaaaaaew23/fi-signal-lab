import Foundation
import UIKit

// MARK: - Store persisten Investigation Engine
// State disimpan tiap perubahan (crash recovery): entri, timeline, baseline,
// input kasus, draft percobaan. Structured log berkategori ikut tersimpan.

enum LogCategory: String, Codable {
    case baseline, experiment, timeline, decision, export, system
}

struct StructuredLogEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var category: LogCategory
    var message: String
    var line: String { "[\(WIBTime.string(timestamp))] [\(category.rawValue)] \(message)" }
}

final class InvestigationStore: ObservableObject {
    @Published private(set) var entries: [ExperimentEntry] = []
    @Published private(set) var timeline: [TimelineEvent] = []
    @Published private(set) var baselines: [BaselineSnapshot] = []
    @Published private(set) var structuredLog: [StructuredLogEntry] = []
    @Published var inputs: CaseInputs {
        didSet { persist(inputs, key: Keys.inputs) }
    }
    /// Draft percobaan yang sedang berjalan (pulih sesudah app ditutup).
    @Published var draftStartedAt: Date? {
        didSet {
            if let draftStartedAt {
                UserDefaults.standard.set(draftStartedAt.timeIntervalSince1970, forKey: Keys.draft)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.draft)
            }
        }
    }

    private enum Keys {
        static let entries = "fisignallab.v4.entries"
        static let timeline = "fisignallab.v4.timeline"
        static let baselines = "fisignallab.v4.baselines"
        static let log = "fisignallab.v4.structuredLog"
        static let inputs = "fisignallab.v4.caseInputs"
        static let draft = "fisignallab.v4.draftStartedAt"
    }

    init() {
        inputs = Self.load(CaseInputs.self, key: Keys.inputs) ?? CaseInputs()
        entries = (Self.load([ExperimentEntry].self, key: Keys.entries) ?? [])
            .sorted { $0.timestamp > $1.timestamp }
        timeline = (Self.load([TimelineEvent].self, key: Keys.timeline) ?? [])
            .sorted { $0.timestamp > $1.timestamp }
        baselines = (Self.load([BaselineSnapshot].self, key: Keys.baselines) ?? [])
            .sorted { $0.timestamp > $1.timestamp }
        structuredLog = Self.load([StructuredLogEntry].self, key: Keys.log) ?? []
        let draftTs = UserDefaults.standard.double(forKey: Keys.draft)
        draftStartedAt = draftTs > 0 ? Date(timeIntervalSince1970: draftTs) : nil
    }

    // MARK: Mutasi

    func addEntry(_ entry: ExperimentEntry) {
        entries.insert(entry, at: 0)
        persist(entries, key: Keys.entries)
        log(.experiment, "\(entry.plmnCode) \(entry.operatorName) \(entry.ratMode.rawValue) → \(entry.result.labelID)")
    }

    func deleteEntry(_ entry: ExperimentEntry) {
        entries.removeAll { $0.id == entry.id }
        persist(entries, key: Keys.entries)
    }

    func addTimeline(_ observation: RegistrationObservation, detail: String = "") {
        let event = TimelineEvent(observation: observation, detail: detail)
        timeline.insert(event, at: 0)
        persist(timeline, key: Keys.timeline)
        inputs.cellularObservation = observation
        log(.timeline, "Observasi cellular: \(observation.label) \(detail)")
    }

    func addBaseline(_ snapshot: BaselineSnapshot) {
        baselines.insert(snapshot, at: 0)
        persist(baselines, key: Keys.baselines)
        if baselines.count > 1 {
            let changes = snapshot.diff(against: baselines[1])
            log(.baseline, changes.isEmpty ? "Baseline baru, tidak ada perubahan konfigurasi."
                                           : "Baseline baru, perubahan: \(changes.joined(separator: "; "))")
        } else {
            log(.baseline, "Baseline pertama dicatat.")
        }
    }

    func log(_ category: LogCategory, _ message: String) {
        structuredLog.append(StructuredLogEntry(category: category, message: message))
        if structuredLog.count > 1000 {
            structuredLog.removeFirst(structuredLog.count - 1000)
        }
        persist(structuredLog, key: Keys.log)
    }

    var decision: DecisionResult {
        DecisionEngine.evaluate(inputs: inputs, entries: entries)
    }

    // MARK: Anti pengulangan membabi buta

    func duplicateWarning(for candidate: ExperimentEntry) -> String? {
        let same = entries.filter { $0.configFingerprint == candidate.configFingerprint }
        guard let last = same.first else { return nil }
        return "Konfigurasi identik sudah dites \(same.count)×, terakhir \(WIBTime.string(last.timestamp)) hasilnya \(last.result.labelID). Tanpa perubahan konfigurasi, pengulangan tidak memberi informasi baru."
    }

    // MARK: Comparison engine

    static func compare(_ a: ExperimentEntry, _ b: ExperimentEntry) -> [String] {
        var lines: [String] = []
        func cmp(_ name: String, _ x: String, _ y: String) {
            lines.append("\(name): \(x.isEmpty ? "—" : x) vs \(y.isEmpty ? "—" : y)\(x == y ? "" : "  ← beda")")
        }
        cmp("PLMN", "\(a.plmnCode) \(a.operatorName)", "\(b.plmnCode) \(b.operatorName)")
        cmp("RAT", a.ratMode.rawValue, b.ratMode.rawValue)
        cmp("Hasil", a.result.labelID, b.result.labelID)
        cmp("Forbidden label", a.forbiddenLabelSeen ? "ya" : "tidak", b.forbiddenLabelSeen ? "ya" : "tidak")
        cmp("APN", a.apn, b.apn)
        cmp("Carrier bundle", a.carrierBundle, b.carrierBundle)
        cmp("Reject cause", a.rejectCause, b.rejectCause)
        cmp("Band", a.band, b.band)
        cmp("RSRP", a.rsrp, b.rsrp)
        cmp("Durasi (detik)", "\(a.durationSeconds)", "\(b.durationSeconds)")
        return lines
    }

    // MARK: Export JSON / CSV / TXT

    struct ExportBundle: Codable {
        var exportedAtWIB: String
        var inputs: CaseInputs
        var entries: [ExperimentEntry]
        var timeline: [TimelineEvent]
        var baselines: [BaselineSnapshot]
        var structuredLog: [String]
    }

    func exportJSON() -> String {
        let bundle = ExportBundle(exportedAtWIB: WIBTime.string(Date()),
                                  inputs: inputs, entries: entries,
                                  timeline: timeline, baselines: baselines,
                                  structuredLog: structuredLog.map { $0.line })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(bundle),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    static func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    func exportCSV() -> String {
        let header = ["timestamp_wib", "plmn", "operator", "rat", "result",
                      "forbidden_label", "duration_s", "apn", "carrier_bundle",
                      "tac", "cell_id", "band", "earfcn", "rsrp", "rsrq",
                      "sinr", "reject_cause", "note"]
        var rows = [header.joined(separator: ",")]
        for e in entries.sorted(by: { $0.timestamp < $1.timestamp }) {
            let fields = [WIBTime.string(e.timestamp), e.plmnCode, e.operatorName,
                          e.ratMode.rawValue, e.result.rawValue,
                          e.forbiddenLabelSeen ? "yes" : "no",
                          "\(e.durationSeconds)", e.apn, e.carrierBundle,
                          e.tac, e.cellID, e.band, e.earfcn, e.rsrp, e.rsrq,
                          e.sinr, e.rejectCause, e.note]
            rows.append(fields.map(Self.csvEscape).joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    func exportTXT() -> String {
        let d = decision
        var lines: [String] = []
        lines.append("FiSignalLab v4 — Technical Evidence Report")
        lines.append("Diekspor: \(WIBTime.string(Date()))")
        lines.append("")
        lines.append("KASUS")
        lines.append("- Plan: \(inputs.planName.isEmpty ? "(belum diisi)" : inputs.planName) — \(inputs.planRoaming.label)")
        lines.append("- Aktivasi: \(inputs.activationStatus); eSIM: \(inputs.esimStatus)")
        lines.append("- Wi-Fi Calling: \(inputs.voWiFi.label) (hanya bukti autentikasi IMS via Wi-Fi)")
        lines.append("- Cellular: \(inputs.cellularObservation.label); first-use AS: \(inputs.firstUseInUS ? "sudah" : "belum")")
        lines.append("- APN: \(inputs.apnCurrent); carrier bundle: \(inputs.carrierBundleVersion.isEmpty ? "(belum diisi)" : inputs.carrierBundleVersion)")
        lines.append("")
        lines.append("DIAGNOSIS (\(d.diagnosisIsConclusive ? "konklusif" : "belum konklusif"))")
        lines.append(d.diagnosis)
        lines.append("")
        lines.append("HIPOTESIS (evidence-driven)")
        for a in d.assessments {
            lines.append("- [\(a.state.rawValue)] \(a.hypothesis.title) — skor \(a.score), \(a.adjustments.count) bukti")
            for adj in a.adjustments {
                lines.append("    \(adj.delta >= 0 ? "+" : "")\(adj.delta) \(adj.reason) [\(adj.evidenceRef)]")
            }
        }
        lines.append("")
        lines.append("EKSPERIMEN BERIKUTNYA")
        lines.append("\(d.nextExperiment.title) — \(d.nextExperiment.reason)")
        lines.append("")
        lines.append("ENTRI EKSPERIMEN (\(entries.count))")
        for e in entries.sorted(by: { $0.timestamp < $1.timestamp }) {
            lines.append("- \(WIBTime.string(e.timestamp)) \(e.plmnCode) \(e.operatorName) \(e.ratMode.rawValue) → \(e.result.labelID)"
                         + (e.forbiddenLabelSeen ? ", Forbidden" : "")
                         + (e.rejectCause.isEmpty ? "" : ", reject \(e.rejectCause)")
                         + (e.note.isEmpty ? "" : " — \(e.note)"))
        }
        lines.append("")
        lines.append("BATAS iOS: IMSI/Ki/EF_FPLMN/NAS reject cause programatik/HSS tidak tersedia; tidak diklaim di laporan ini.")
        return lines.joined(separator: "\n")
    }

    /// Tulis ekspor ke file sementara untuk share sheet.
    func exportFile(kind: String) -> URL? {
        let (name, content): (String, String)
        switch kind {
        case "json": (name, content) = ("FiSignalLab-evidence.json", exportJSON())
        case "csv": (name, content) = ("FiSignalLab-experiments.csv", exportCSV())
        default: (name, content) = ("FiSignalLab-evidence.txt", exportTXT())
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            log(.export, "Ekspor \(name)")
            return url
        } catch {
            log(.export, "Ekspor \(name) gagal: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: Baseline collection (async, API publik)

    @MainActor
    func collectBaseline(diagnosis: DiagnosisService) async {
        diagnosis.refresh()
        // Beri NWPathMonitor kesempatan memperbarui path.
        try? await Task.sleep(nanoseconds: 300_000_000)
        let snap = diagnosis.snapshot
        var baseline = BaselineSnapshot()
        baseline.iosVersion = UIDevice.current.systemVersion
        baseline.deviceModel = UIDevice.current.model
        baseline.carrierName = snap.carrierName ?? ""
        baseline.mcc = snap.mobileCountryCode ?? ""
        baseline.mnc = snap.mobileNetworkCode ?? ""
        baseline.isoCountryCode = snap.isoCountryCode ?? ""
        baseline.radioAccessTechnology = snap.radioAccessTechnology ?? ""
        baseline.pathStatus = snap.pathStatus
        baseline.usesWiFi = snap.usesWiFi
        baseline.usesCellular = snap.usesCellular
        baseline.cellularDataState = snap.cellularDataState
        baseline.carrierBundleVersion = inputs.carrierBundleVersion
        baseline.apn = inputs.apnCurrent
        addBaseline(baseline)
    }

    // MARK: Persistence helpers

    private func persist<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
