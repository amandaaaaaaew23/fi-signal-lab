import Foundation

// MARK: - FiSignalLab v4 Investigation Engine: model inti
//
// Prinsip: semua data di sini adalah (a) snapshot API publik iOS, atau
// (b) observasi manual pengguna (Settings / Field Test). Tidak ada data
// baseband/HSS yang dikarang; yang tidak tersedia di iOS dinyatakan eksplisit.

enum WIBTime {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.timeZone = TimeZone(identifier: "Asia/Jakarta")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss 'WIB'"
        return f
    }()
    static func string(_ date: Date) -> String { formatter.string(from: date) }
}

enum VoWiFiStatus: String, Codable, CaseIterable, Identifiable {
    case unknown, success, failed
    var id: String { rawValue }
    var label: String {
        switch self {
        case .unknown: return "Belum dites"
        case .success: return "Berhasil"
        case .failed: return "Gagal"
        }
    }
}

enum PlanRoamingStatus: String, Codable, CaseIterable, Identifiable {
    case unknown, included, notIncluded
    var id: String { rawValue }
    var label: String {
        switch self {
        case .unknown: return "Belum dipastikan"
        case .included: return "Plan termasuk roaming internasional"
        case .notIncluded: return "Plan TIDAK termasuk roaming internasional"
        }
    }
}

enum RATMode: String, Codable, CaseIterable, Identifiable {
    case lteOnly = "LTE"
    case fiveGAuto = "5G Auto"
    case fiveGOn = "5G On"
    var id: String { rawValue }
}

struct TargetPLMN: Identifiable, Hashable {
    let code: String        // "510-10"
    let operatorName: String
    var id: String { code }
    static let targets: [TargetPLMN] = [
        TargetPLMN(code: "510-10", operatorName: "Telkomsel"),
        TargetPLMN(code: "510-11", operatorName: "XL Axiata"),
        TargetPLMN(code: "510-01", operatorName: "Indosat Ooredoo")
    ]
}

/// Satu percobaan registrasi terstruktur (v4). Field radio (TAC, Cell ID,
/// band, EARFCN, RSRP/RSRQ/SINR, reject cause) hanya bisa diisi manual dari
/// Field Test Mode; API publik iOS tidak menyediakannya.
struct ExperimentEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var plmnCode: String
    var operatorName: String
    var ratMode: RATMode
    var result: NetworkTestResult
    var forbiddenLabelSeen: Bool = false
    var durationSeconds: Int = 0
    var apn: String = "h2g2"
    var carrierBundle: String = ""
    var tac: String = ""
    var cellID: String = ""
    var band: String = ""
    var earfcn: String = ""
    var rsrp: String = ""
    var rsrq: String = ""
    var sinr: String = ""
    var rejectCause: String = ""   // mis. "#13" bila tampil di Field Test
    var note: String = ""

    /// Sidik konfigurasi untuk deteksi pengulangan membabi buta.
    var configFingerprint: String {
        [plmnCode, ratMode.rawValue, apn.lowercased(), carrierBundle.lowercased()]
            .joined(separator: "|")
    }
}

enum RegistrationObservation: String, Codable, CaseIterable, Identifiable {
    case searching, noService, sos, registered, unknown
    var id: String { rawValue }
    var label: String {
        switch self {
        case .searching: return "Searching"
        case .noService: return "No Service"
        case .sos: return "SOS"
        case .registered: return "Registered (sinyal + operator tampil)"
        case .unknown: return "Tidak diketahui"
        }
    }
}

struct TimelineEvent: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var observation: RegistrationObservation
    var detail: String = ""
}

/// Snapshot baseline dari API publik + input manual versi bundle/APN.
struct BaselineSnapshot: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var iosVersion: String = ""
    var deviceModel: String = ""
    var carrierName: String = ""
    var mcc: String = ""
    var mnc: String = ""
    var isoCountryCode: String = ""
    var radioAccessTechnology: String = ""
    var pathStatus: String = ""
    var usesWiFi: Bool = false
    var usesCellular: Bool = false
    var cellularDataState: String = ""
    var carrierBundleVersion: String = ""  // input manual dari Settings > About
    var apn: String = ""                   // input manual / profil terpasang

    func diff(against other: BaselineSnapshot) -> [String] {
        var changes: [String] = []
        func cmp(_ name: String, _ a: String, _ b: String) {
            if a != b { changes.append("\(name): \(b.isEmpty ? "—" : b) → \(a.isEmpty ? "—" : a)") }
        }
        cmp("iOS", iosVersion, other.iosVersion)
        cmp("Carrier", carrierName, other.carrierName)
        cmp("MCC", mcc, other.mcc)
        cmp("MNC", mnc, other.mnc)
        cmp("RAT", radioAccessTechnology, other.radioAccessTechnology)
        cmp("Path", pathStatus, other.pathStatus)
        cmp("Data seluler", cellularDataState, other.cellularDataState)
        cmp("Carrier bundle", carrierBundleVersion, other.carrierBundleVersion)
        cmp("APN", apn, other.apn)
        if usesWiFi != other.usesWiFi { changes.append("Wi-Fi path: \(other.usesWiFi) → \(usesWiFi)") }
        if usesCellular != other.usesCellular { changes.append("Cellular path: \(other.usesCellular) → \(usesCellular)") }
        return changes
    }
}

/// Input kasus yang dinyatakan pengguna / dicatat di app.
struct CaseInputs: Codable, Equatable {
    var planName: String = ""
    var planRoaming: PlanRoamingStatus = .unknown
    var activationStatus: String = "Active"
    var esimStatus: String = "Terpasang, Active"
    var voWiFi: VoWiFiStatus = .unknown
    var cellularObservation: RegistrationObservation = .sos
    var carrierBundleVersion: String = ""
    var apnCurrent: String = "h2g2"
    var bundleSwapTestedNoChange: Bool = false
    var firstUseInUS: Bool = false
}
