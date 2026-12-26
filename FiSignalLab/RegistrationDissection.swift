import Foundation

/// Modul "Bedah Registrasi" (v3): sistem eksperimen untuk menemukan
/// celah kenapa line Google Fi ditolak registrasi roaming di Indonesia.
///
/// Prinsipnya: tiap percobaan menghasilkan DATA (serving PLMN, reject
/// cause, RSRP, band), bukan tebakan. Reject cause dari jaringan adalah
/// petunjuk paling jujur soal di lapis mana penolakan terjadi:
/// - #11 PLMN not allowed: operator yang dipilih tidak diizinkan untuk
///   langganan ini (daftar PLMN terlarang di SIM / roaming tidak dibuka
///   untuk operator itu).
/// - #13 Roaming not allowed in this tracking area: roaming ditolak di
///   area ini — izin roaming langganan belum aktif.
/// - #15 No suitable cells in tracking area: tidak ada sel yang cocok
///   (band/teknologi), masalah radio, bukan izin.
/// - #17 Network failure: kegagalan jaringan sementara, coba lagi.
///
/// App hanya mencatat observasi; Field Test Mode adalah menu diagnostik
/// bawaan iOS, dibuka manual oleh pengguna dari dial pad.

enum ExperimentStage: String, Codable, CaseIterable, Identifiable {
    case baselinePLMN
    case fieldTest
    case bundleSwap
    case retestOperators
    case apnVariants
    case revert

    var id: String { rawValue }

    var title: String {
        switch self {
        case .baselinePLMN: return "1. Baseline manual PLMN"
        case .fieldTest: return "2. Baca Field Test"
        case .bundleSwap: return "3. Swap bundle CarrierSelector"
        case .retestOperators: return "4. Tes ulang 3 operator"
        case .apnVariants: return "5. Varian APN/IMS"
        case .revert: return "6. Revert"
        }
    }

    var hypothesis: String {
        switch self {
        case .baselinePLMN:
            return "Automatic selection menyembunyikan penolakan; memilih operator manual memaksa jaringan menjawab accept/reject yang bisa dicatat."
        case .fieldTest:
            return "Reject cause + serving PLMN menunjukkan lapis penolakan: izin langganan, area roaming, atau radio."
        case .bundleSwap:
            return "Flag lokal carrier bundle ikut menghalangi registrasi; bundle Apple-signed lain yang kompatibel mengubah jawaban jaringan."
        case .retestOperators:
            return "Kalau bundle berpengaruh, hasil 3 operator berubah dari baseline; kalau sama persis, penolakan murni sisi server."
        case .apnVariants:
            return "Sesudah registrasi diterima, APN/IMS menentukan data dan VoLTE/VoWiFi; varian h2g2/h2g2-t/ims dites satu per satu."
        case .revert:
            return "Reset bindings mengembalikan profil bawaan iOS; status kembali seperti baseline membuktikan eksperimen bersih."
        }
    }

    var steps: String {
        switch self {
        case .baselinePLMN:
            return "Tab Tes Operator: manual pilih Telkomsel, XL, Indosat bergantian, tunggu 2–3 menit tiap operator, catat hasil + timer. Kembalikan Automatic."
        case .fieldTest:
            return "Dial *3001#12345#* lalu panggil. Catat serving PLMN, reject cause bila tampil, RSRP, band. Ulangi saat memilih operator manual."
        case .bundleSwap:
            return "Tab Eksperimen: pre-flight lengkap, swap bundle keluarga T-Mobile AS versi sama via CarrierSelector USB, verifikasi About > Carrier berubah."
        case .retestOperators:
            return "Ulangi manual PLMN 3 operator persis seperti baseline, catat di logger gabungan dengan bundle sesudah swap."
        case .apnVariants:
            return "Hanya bila ada operator yang Terhubung: tes profil APN h2g2, lalu h2g2-t, lalu ims, satu per satu, catat data/VoLTE tiap varian."
        case .revert:
            return "Reset bindings (RESET) di CarrierSelector, verifikasi carrier + APN h2g2 + status line kembali seperti baseline."
        }
    }

    var dataRecorded: String {
        switch self {
        case .baselinePLMN: return "Operator, hasil, durasi tunggu, catatan."
        case .fieldTest: return "Serving PLMN, reject cause, RSRP (dBm), band, teknologi radio."
        case .bundleSwap: return "Bundle sebelum → sesudah, versi iOS, APN sebelum."
        case .retestOperators: return "Operator, hasil, durasi, reject cause, bundle aktif."
        case .apnVariants: return "Varian APN, data jalan/tidak, VoLTE/VoWiFi tampil/tidak."
        case .revert: return "Carrier sesudah revert, APN, status line akhir."
        }
    }

    var decisionBranch: String {
        switch self {
        case .baselinePLMN:
            return "Ada operator Terhubung → lompat ke tahap 5. Semua ditolak/SOS → lanjut tahap 2."
        case .fieldTest:
            return "Reject #11/#13 → penolakan izin, lanjut tahap 3 untuk tes hipotesis bundle. #15 → masalah band/sel, coba lokasi/operator lain. #17 → ulangi percobaan."
        case .bundleSwap:
            return "Carrier di About berubah → tahap 4. Tool menolak/rollback → catat error persisnya, jangan paksa expert mode tanpa membaca peringatan."
        case .retestOperators:
            return "Hasil berubah dari baseline → celah ketemu, dokumentasikan bundle + operatornya. Sama persis → bundle bukan penghalang; revert lalu eskalasi support dengan data."
        case .apnVariants:
            return "Data jalan di satu varian → kunci varian itu. Semua mati → registrasi saja tidak cukup, catat untuk support."
        case .revert:
            return "Status sama seperti baseline → eksperimen bersih, data siap dilaporkan. Beda → Reset Network Settings, catat bedanya."
        }
    }
}

/// Penjelasan reject cause LTE (EMM cause) yang relevan.
struct RejectCauseInfo: Identifiable {
    let code: String
    let name: String
    let meaningID: String
    var id: String { code }

    static let relevant: [RejectCauseInfo] = [
        RejectCauseInfo(
            code: "#11",
            name: "PLMN not allowed",
            meaningID: "Operator yang dipilih tidak diizinkan untuk langganan ini. Biasanya PLMN masuk daftar terlarang di SIM atau roaming ke operator itu tidak dibuka. Coba partner lain; kalau semua partner #11, izin roaming line belum dibuka sisi server."
        ),
        RejectCauseInfo(
            code: "#13",
            name: "Roaming not allowed in this tracking area",
            meaningID: "Roaming ditolak di area ini. Ini tanda izin roaming langganan belum aktif — pola yang cocok dengan syarat aktivasi+pakai di AS belum terpenuhi."
        ),
        RejectCauseInfo(
            code: "#15",
            name: "No suitable cells in tracking area",
            meaningID: "Tidak ada sel yang cocok (band/teknologi) di area ini. Masalah radio/cakupan, bukan izin. Pindah lokasi atau operator lain."
        ),
        RejectCauseInfo(
            code: "#17",
            name: "Network failure",
            meaningID: "Kegagalan jaringan sementara. Ulangi percobaan; kalau selalu #17 di semua operator, catat jam dan lokasinya untuk support."
        )
    ]
}

/// Satu entri logger gabungan: mengikat tahap, operator, bundle, APN,
/// reject cause, dan hasil akhir dalam satu catatan eksperimen.
struct CombinedExperimentEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var timestamp: Date
    var stage: ExperimentStage
    var operatorName: String
    var bundleBefore: String
    var bundleAfter: String
    var apn: String
    var rejectCause: String
    var servingPLMN: String
    var rsrp: String
    var band: String
    var result: NetworkTestResult
    var note: String
}

final class CombinedExperimentStore: ObservableObject {
    @Published private(set) var entries: [CombinedExperimentEntry] = []
    private let key = "fisignallab.combinedExperiments.v3"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([CombinedExperimentEntry].self, from: data) {
            entries = decoded.sorted { $0.timestamp > $1.timestamp }
        }
    }

    func add(_ entry: CombinedExperimentEntry) {
        entries.insert(entry, at: 0)
        persist()
    }

    func delete(_ entry: CombinedExperimentEntry) {
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    /// Laporan gabungan siap salin/share (Indonesia).
    func exportReport() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss zzz"
        var lines: [String] = []
        lines.append("FiSignalLab — Laporan Gabungan Bedah Registrasi")
        lines.append("Diekspor: \(formatter.string(from: Date()))")
        lines.append("Total entri: \(entries.count)")
        lines.append("")
        for entry in entries.sorted(by: { $0.timestamp < $1.timestamp }) {
            lines.append("[\(formatter.string(from: entry.timestamp))] \(entry.stage.title)")
            lines.append("  Operator: \(entry.operatorName) | Hasil: \(entry.result.labelID)")
            lines.append("  Bundle: \(entry.bundleBefore) -> \(entry.bundleAfter) | APN: \(entry.apn)")
            lines.append("  Reject cause: \(entry.rejectCause.isEmpty ? "-" : entry.rejectCause) | Serving PLMN: \(entry.servingPLMN.isEmpty ? "-" : entry.servingPLMN)")
            lines.append("  RSRP: \(entry.rsrp.isEmpty ? "-" : entry.rsrp) | Band: \(entry.band.isEmpty ? "-" : entry.band)")
            if !entry.note.isEmpty {
                lines.append("  Catatan: \(entry.note)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
