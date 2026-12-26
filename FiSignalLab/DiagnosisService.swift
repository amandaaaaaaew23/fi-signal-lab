import Foundation
import Network
import CoreTelephony

/// Snapshot diagnosis dari API publik saja.
/// Nilai kosong ditampilkan apa adanya sebagai "tidak tersedia dari API publik".
struct DiagnosisSnapshot {
    var timestamp: Date = Date()
    var pathStatus: String = "—"
    var usesWiFi: Bool = false
    var usesCellular: Bool = false
    var usesWiredEthernet: Bool = false
    var isExpensive: Bool = false
    var isConstrained: Bool = false
    var carrierName: String?
    var mobileCountryCode: String?
    var mobileNetworkCode: String?
    var isoCountryCode: String?
    var radioAccessTechnology: String?
    var cellularDataState: String = "—"

    var reportText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        func val(_ s: String?) -> String {
            guard let s, !s.isEmpty else { return "tidak tersedia dari API publik" }
            return s
        }
        return """
        FiSignalLab — Laporan Diagnosis
        Waktu: \(f.string(from: timestamp))

        Jalur jaringan (NWPathMonitor)
        - Status path: \(pathStatus)
        - Wi-Fi: \(usesWiFi ? "ya" : "tidak")
        - Seluler: \(usesCellular ? "ya" : "tidak")
        - Ethernet: \(usesWiredEthernet ? "ya" : "tidak")
        - Expensive (kuota terbatas): \(isExpensive ? "ya" : "tidak")
        - Constrained (Low Data Mode): \(isConstrained ? "ya" : "tidak")

        Carrier (CoreTelephony, API publik)
        - Nama carrier: \(val(carrierName))
        - MCC: \(val(mobileCountryCode))
        - MNC: \(val(mobileNetworkCode))
        - Kode negara ISO: \(val(isoCountryCode))
        - Radio access technology: \(val(radioAccessTechnology))
        - Status data seluler app: \(cellularDataState)

        Catatan jujur: app non-jailbreak tidak bisa memaksa registrasi tower,
        mengubah baseband/IMS, spoof lokasi ke carrier, atau melewati syarat
        aktivasi Google Fi di AS. Ini alat diagnosis + panduan, bukan pemalsu sinyal.
        """
    }
}

final class DiagnosisService: ObservableObject {
    @Published private(set) var snapshot = DiagnosisSnapshot()

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.bayybays.fisignallab.pathmonitor")
    private var latestPath: NWPath?

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.latestPath = path
                self?.rebuild()
            }
        }
        monitor.start(queue: queue)
        rebuild()
    }

    deinit {
        monitor.cancel()
    }

    func refresh() {
        rebuild()
    }

    private func rebuild() {
        var snap = DiagnosisSnapshot()
        snap.timestamp = Date()

        if let path = latestPath {
            switch path.status {
            case .satisfied: snap.pathStatus = "satisfied (ada jalur internet)"
            case .unsatisfied: snap.pathStatus = "unsatisfied (tidak ada jalur internet)"
            case .requiresConnection: snap.pathStatus = "requiresConnection (perlu koneksi)"
            @unknown default: snap.pathStatus = "tidak dikenal"
            }
            snap.usesWiFi = path.usesInterfaceType(.wifi)
            snap.usesCellular = path.usesInterfaceType(.cellular)
            snap.usesWiredEthernet = path.usesInterfaceType(.wiredEthernet)
            snap.isExpensive = path.isExpensive
            snap.isConstrained = path.isConstrained
        } else {
            snap.pathStatus = "menunggu data NWPathMonitor…"
        }

        // CoreTelephony — API publik. Di iOS 16+ sebagian properti CTCarrier
        // deprecated dan bisa mengembalikan nilai kosong/generik; itu normal
        // dan ditampilkan apa adanya, tidak dikarang.
        let info = CTTelephonyNetworkInfo()
        if let providers = info.serviceSubscriberCellularProviders,
           let carrier = providers.values.first {
            snap.carrierName = carrier.carrierName
            snap.mobileCountryCode = carrier.mobileCountryCode
            snap.mobileNetworkCode = carrier.mobileNetworkCode
            snap.isoCountryCode = carrier.isoCountryCode
        }
        if let techs = info.serviceCurrentRadioAccessTechnology,
           let raw = techs.values.first {
            snap.radioAccessTechnology = Self.friendlyRadioTech(raw)
        }

        let cellularData = CTCellularData()
        switch cellularData.restrictedState {
        case .restricted:
            snap.cellularDataState = "restricted (data seluler dibatasi untuk app ini)"
        case .notRestricted:
            snap.cellularDataState = "notRestricted (tidak dibatasi)"
        case .restrictedStateUnknown:
            snap.cellularDataState = "unknown (tidak diketahui)"
        @unknown default:
            snap.cellularDataState = "tidak dikenal"
        }

        snapshot = snap
    }

    private static func friendlyRadioTech(_ raw: String) -> String {
        let map: [String: String] = [
            CTRadioAccessTechnologyGPRS: "GPRS (2G)",
            CTRadioAccessTechnologyEdge: "EDGE (2G)",
            CTRadioAccessTechnologyWCDMA: "WCDMA (3G)",
            CTRadioAccessTechnologyHSDPA: "HSDPA (3G)",
            CTRadioAccessTechnologyHSUPA: "HSUPA (3G)",
            CTRadioAccessTechnologyCDMA1x: "CDMA 1x",
            CTRadioAccessTechnologyCDMAEVDORev0: "CDMA EV-DO Rev.0",
            CTRadioAccessTechnologyCDMAEVDORevA: "CDMA EV-DO Rev.A",
            CTRadioAccessTechnologyCDMAEVDORevB: "CDMA EV-DO Rev.B",
            CTRadioAccessTechnologyeHRPD: "eHRPD",
            CTRadioAccessTechnologyLTE: "LTE (4G)",
            CTRadioAccessTechnologyNRNSA: "NR NSA (5G non-standalone)",
            CTRadioAccessTechnologyNR: "NR (5G standalone)"
        ]
        return map[raw] ?? raw
    }
}
