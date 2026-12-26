import Foundation
import UIKit

/// Info perangkat dari API publik: UIDevice + identifier model (uname).
/// Versi carrier bundle TIDAK bisa dibaca API publik — pengguna mencatatnya
/// manual dari Settings > General > About, app hanya menyimpannya.
enum DeviceInfo {
    static var modelIdentifier: String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let machine = withUnsafeBytes(of: &sysinfo.machine) { raw -> String in
            guard let base = raw.baseAddress else { return "unknown" }
            return String(cString: base.assumingMemoryBound(to: CChar.self))
        }
        return machine.isEmpty ? "unknown" : machine
    }

    static var systemDescription: String {
        "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }

    static var deviceDescription: String {
        "\(UIDevice.current.model) (\(modelIdentifier))"
    }

    static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

/// Generator laporan lengkap untuk support Google Fi.
/// Menggabungkan: diagnosis CoreTelephony/NWPathMonitor, riwayat tes
/// Manual Network Selection, status checklist, versi carrier bundle
/// (catatan manual pengguna), perangkat + iOS, timestamp.
/// Dua versi: Bahasa Inggris (siap tempel ke support) dan Bahasa Indonesia.
enum SupportReport {
    static let carrierBundleDefaultsKey = "fisignallab.carrierBundleVersion"

    static func english(diagnosis: DiagnosisSnapshot,
                        tests: [NetworkSelectionTest],
                        carrierBundleVersion: String,
                        generatedAt: Date = Date()) -> String {
        let checked = ChecklistData.checkedIDs()
        var lines: [String] = []
        lines.append("Subject: Google Fi line shows SOS / No Service in Indonesia — manual network selection rejected")
        lines.append("")
        lines.append("Hello Google Fi Support,")
        lines.append("")
        lines.append("My Google Fi line shows SOS / No Service on my iPhone in Indonesia and cannot register on any local network. Below is a structured report from my own testing. Please check whether this line is provisioned and eligible for international roaming, and whether the US activation requirement is recorded as fulfilled for this line.")
        lines.append("")
        lines.append("Device and line")
        lines.append("- Device: \(DeviceInfo.deviceDescription)")
        lines.append("- OS: \(DeviceInfo.systemDescription)")
        lines.append("- Carrier bundle version (Settings > General > About, recorded manually): \(carrierBundleVersion.isEmpty ? "not recorded" : carrierBundleVersion)")
        lines.append("- Location of testing: Indonesia")
        lines.append("- Report generated: \(stamp(generatedAt, locale: "en_US_POSIX"))")
        lines.append("- Generated with FiSignalLab \(DeviceInfo.appVersion) (diagnostics only, public iOS APIs)")
        lines.append("")
        lines.append("1) Current status (CoreTelephony / NWPathMonitor, public APIs)")
        lines.append("- Network path: \(diagnosis.pathStatus)")
        lines.append("- Wi-Fi path: \(diagnosis.usesWiFi ? "yes" : "no"); cellular path: \(diagnosis.usesCellular ? "yes" : "no")")
        lines.append("- Carrier name: \(valueEN(diagnosis.carrierName))")
        lines.append("- MCC: \(valueEN(diagnosis.mobileCountryCode)); MNC: \(valueEN(diagnosis.mobileNetworkCode)); ISO country: \(valueEN(diagnosis.isoCountryCode))")
        lines.append("- Radio access technology: \(valueEN(diagnosis.radioAccessTechnology))")
        lines.append("- App cellular data state: \(diagnosis.cellularDataState)")
        lines.append("- Diagnosis taken: \(stamp(diagnosis.timestamp, locale: "en_US_POSIX"))")
        lines.append("")
        lines.append("2) Manual network selection tests in Indonesia")
        lines.append("Method: Settings > Cellular > Google Fi line > Network Selection, Automatic OFF, select operator, wait, observe signal indicator. Telkomsel, XL Axiata, and Indosat Ooredoo are the listed T-Mobile roaming partners in Indonesia (as of 31 Oct 2026).")
        if tests.isEmpty {
            lines.append("- No manual network selection tests recorded yet.")
        } else {
            for test in tests.sorted(by: { $0.startedAt < $1.startedAt }) {
                var line = "- \(stamp(test.startedAt, locale: "en_US_POSIX")) — \(test.operatorName)"
                line += test.isListedPartner ? " (listed roaming partner)" : " (not a listed roaming partner)"
                line += " — waited \(test.durationText) (mm:ss) — result: \(test.result.labelEN)"
                if !test.note.isEmpty {
                    line += " — note: \(test.note)"
                }
                lines.append(line)
            }
        }
        lines.append("")
        lines.append("3) Steps already tried")
        for step in ChecklistData.steps {
            lines.append("- [\(checked.contains(step.id) ? "x" : " ")] \(step.titleEN)")
        }
        lines.append("")
        lines.append("4) Request")
        lines.append("Please confirm: (a) whether this line completed the required first activation and use in the United States, (b) whether international roaming / Service outside US is provisioned on the network side for this line, and (c) what exact step is required to restore cellular registration in Indonesia. I need cellular signal, not only Wi-Fi Calling.")
        lines.append("")
        lines.append("Thank you.")
        return lines.joined(separator: "\n")
    }

    static func indonesian(diagnosis: DiagnosisSnapshot,
                           tests: [NetworkSelectionTest],
                           carrierBundleVersion: String,
                           generatedAt: Date = Date()) -> String {
        let checked = ChecklistData.checkedIDs()
        var lines: [String] = []
        lines.append("Laporan FiSignalLab — line Google Fi SOS / No Service di Indonesia")
        lines.append("")
        lines.append("Perangkat dan line")
        lines.append("- Perangkat: \(DeviceInfo.deviceDescription)")
        lines.append("- OS: \(DeviceInfo.systemDescription)")
        lines.append("- Versi carrier bundle (Settings > General > About, dicatat manual): \(carrierBundleVersion.isEmpty ? "belum dicatat" : carrierBundleVersion)")
        lines.append("- Lokasi pengujian: Indonesia")
        lines.append("- Laporan dibuat: \(stamp(generatedAt, locale: "id_ID"))")
        lines.append("- Dibuat dengan FiSignalLab \(DeviceInfo.appVersion) (diagnosis saja, API publik iOS)")
        lines.append("")
        lines.append("1) Status saat ini (CoreTelephony / NWPathMonitor, API publik)")
        lines.append("- Jalur jaringan: \(diagnosis.pathStatus)")
        lines.append("- Jalur Wi-Fi: \(diagnosis.usesWiFi ? "ya" : "tidak"); jalur seluler: \(diagnosis.usesCellular ? "ya" : "tidak")")
        lines.append("- Nama carrier: \(valueID(diagnosis.carrierName))")
        lines.append("- MCC: \(valueID(diagnosis.mobileCountryCode)); MNC: \(valueID(diagnosis.mobileNetworkCode)); kode negara ISO: \(valueID(diagnosis.isoCountryCode))")
        lines.append("- Radio access technology: \(valueID(diagnosis.radioAccessTechnology))")
        lines.append("- Status data seluler app: \(diagnosis.cellularDataState)")
        lines.append("- Diagnosis diambil: \(stamp(diagnosis.timestamp, locale: "id_ID"))")
        lines.append("")
        lines.append("2) Tes Manual Network Selection di Indonesia")
        lines.append("Metode: Settings > Cellular > line Google Fi > Network Selection, Automatic OFF, pilih operator, tunggu, amati indikator sinyal. Telkomsel, XL Axiata, dan Indosat Ooredoo adalah partner roaming T-Mobile terdaftar di Indonesia (per 31 Oktober 2026).")
        if tests.isEmpty {
            lines.append("- Belum ada tes network selection yang tercatat.")
        } else {
            for test in tests.sorted(by: { $0.startedAt < $1.startedAt }) {
                var line = "- \(stamp(test.startedAt, locale: "id_ID")) — \(test.operatorName)"
                line += test.isListedPartner ? " (partner roaming terdaftar)" : " (bukan partner terdaftar)"
                line += " — menunggu \(test.durationText) (mm:ss) — hasil: \(test.result.labelID)"
                if !test.note.isEmpty {
                    line += " — catatan: \(test.note)"
                }
                lines.append(line)
            }
        }
        lines.append("")
        lines.append("3) Langkah yang sudah dicoba")
        for step in ChecklistData.steps {
            lines.append("- [\(checked.contains(step.id) ? "x" : " ")] \(step.title)")
        }
        lines.append("")
        lines.append("Catatan jujur: app non-jailbreak tidak bisa memaksa registrasi tower atau membuka roaming. Registrasi diputuskan server operator (HLR). Laporan ini bukti pengujian untuk support Google Fi, bukan alat pemaksa sinyal.")
        return lines.joined(separator: "\n")
    }

    private static func valueEN(_ s: String?) -> String {
        guard let s, !s.isEmpty else { return "not available from public API" }
        return s
    }

    private static func valueID(_ s: String?) -> String {
        guard let s, !s.isEmpty else { return "tidak tersedia dari API publik" }
        return s
    }

    /// "2026-12-27 05:20:31 Asia/Jakarta (UTC+7)"
    private static func stamp(_ date: Date, locale: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: locale)
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let tz = TimeZone.current
        let offsetHours = Double(tz.secondsFromGMT(for: date)) / 3600.0
        let offsetText: String
        if offsetHours == offsetHours.rounded() {
            offsetText = String(format: "UTC%+d", Int(offsetHours))
        } else {
            offsetText = String(format: "UTC%+.1f", offsetHours)
        }
        return "\(f.string(from: date)) \(tz.identifier) (\(offsetText))"
    }
}
