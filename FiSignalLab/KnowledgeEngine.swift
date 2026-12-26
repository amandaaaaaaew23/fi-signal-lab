import Foundation

// MARK: - Protocol / Roaming Knowledge Engine (data terstruktur, bukan teks lepas)
// Basis: 3GPP TS 23.122 (PLMN selection & FPLMN), TS 24.301 (EMM causes),
// TS 29.272 (Diameter S6a AIR/AIA/ULR/ULA), GSMA IR.73 (steering of roaming),
// LTE attach procedure. Ini pengetahuan protokol umum, BUKAN klaim akses ke
// HSS/NAS/FPLMN perangkat pengguna — data itu tidak tersedia di iOS publik.

enum FailureLayer: String, Codable, CaseIterable {
    case device = "Perangkat"
    case esim = "eSIM / profil"
    case radio = "Radio / band"
    case visitedNetwork = "Jaringan visited (partner)"
    case homeProvisioning = "Provisioning home (HSS/UDM)"
    case policy = "Kebijakan Google Fi"
    case ims = "IMS / VoWiFi"
    case configuration = "Konfigurasi (APN/bundle)"
}

enum HypothesisID: String, Codable, CaseIterable, Identifiable {
    case roamingAuthorizationBar      // bar first-use di AS ditegakkan sisi home
    case provisioningInconsistency    // backend Fi vs HSS tidak sinkron
    case fplmnLock                    // PLMN masuk daftar terlarang di SIM
    case steeringOfRoaming            // steering mengarahkan/menolak partner
    case partnerRestriction           // partner tertentu tidak diizinkan
    case entitlementMismatch          // entitlement roaming akun vs subscription beda
    case ratRestriction               // pembatasan LTE/5G
    case imsiRoamingProvisioning      // IMSI belum terprovisioning roaming
    case imsCredentialFailure         // kredensial IMS/autentikasi gagal
    case planWithoutRoaming           // plan tidak termasuk roaming internasional
    case bandOrDevice                 // band/perangkat tidak cocok
    case apnConfiguration             // APN salah
    case carrierBundle                // flag carrier bundle lokal
    var id: String { rawValue }
}

struct Hypothesis: Identifiable {
    let id: HypothesisID
    let title: String
    let layer: FailureLayer
    let summary: String
    let discriminatingEvidence: String  // bukti yang membedakannya dari hipotesis mirip
    let alternatives: [HypothesisID]
}

enum KnowledgeEngine {
    static let hypotheses: [Hypothesis] = [
        Hypothesis(id: .roamingAuthorizationBar,
                   title: "Roaming authorization bar (first-use AS)",
                   layer: .policy,
                   summary: "Syarat aktivasi+pakai pertama di AS belum terpenuhi sehingga otorisasi roaming ditahan sisi home network sampai syarat terpenuhi.",
                   discriminatingEvidence: "Support mengonfirmasi first-use restriction masih aktif di subscription; atau registrasi langsung berhasil sesudah first-use AS. Tanpa konfirmasi itu, gejalanya identik dengan provisioning inconsistency.",
                   alternatives: [.provisioningInconsistency, .entitlementMismatch]),
        Hypothesis(id: .provisioningInconsistency,
                   title: "Provisioning inconsistency backend ↔ HSS/UDM",
                   layer: .homeProvisioning,
                   summary: "Status akun/line di backend Fi (Active, roaming ON) tidak sinkron dengan subscription di HSS/UDM T-Mobile, sehingga ULR ditolak walau akun terlihat benar.",
                   discriminatingEvidence: "Support menemukan mismatch lalu re-provision/refresh entitlement dan registrasi berubah sesudahnya; atau support menyatakan tidak ada bar kebijakan tetapi HSS menolak. Pembeda dari bar kebijakan hanya bisa dari sisi support/HSS.",
                   alternatives: [.roamingAuthorizationBar, .imsiRoamingProvisioning]),
        Hypothesis(id: .fplmnLock,
                   title: "FPLMN lock di eSIM",
                   layer: .esim,
                   summary: "Reject #11 menulis PLMN ke daftar terlarang (EF_FPLMN, TS 23.122); PLMN itu tidak dicoba otomatis lagi sampai manual selection / refresh profil.",
                   discriminatingEvidence: "Label Forbidden pada operator di daftar manual; manual selection tetap boleh mencoba. FPLMN tidak bisa dibaca dari iOS publik — hanya indikasi label + perilaku.",
                   alternatives: [.partnerRestriction, .steeringOfRoaming]),
        Hypothesis(id: .steeringOfRoaming,
                   title: "Steering of Roaming (GSMA IR.73)",
                   layer: .homeProvisioning,
                   summary: "Home network mengarahkan UE ke partner pilihan; penolakan di partner non-pilihan bisa berupa reject yang memicu pemilihan ulang.",
                   discriminatingEvidence: "Satu partner diterima, partner lain ditolak konsisten; atau pola reject berubah antar percobaan tanpa perubahan konfigurasi.",
                   alternatives: [.partnerRestriction, .fplmnLock]),
        Hypothesis(id: .partnerRestriction,
                   title: "Partner restriction",
                   layer: .visitedNetwork,
                   summary: "Partner Indonesia tertentu tidak diizinkan untuk plan/subscription ini.",
                   discriminatingEvidence: "Hasil berbeda antar 510-10/510-11/510-01 pada konfigurasi identik. Semua partner ditolak melemahkan hipotesis ini.",
                   alternatives: [.roamingAuthorizationBar, .steeringOfRoaming]),
        Hypothesis(id: .entitlementMismatch,
                   title: "Entitlement mismatch",
                   layer: .homeProvisioning,
                   summary: "Entitlement roaming di akun (Service outside US ON) tidak tercermin di subscription HSS.",
                   discriminatingEvidence: "Toggle akun ON + semua PLMN ditolak + support refresh entitlement mengubah hasil.",
                   alternatives: [.provisioningInconsistency, .roamingAuthorizationBar]),
        Hypothesis(id: .ratRestriction,
                   title: "RAT restriction (LTE vs 5G)",
                   layer: .radio,
                   summary: "Registrasi dibatasi pada teknologi radio tertentu; mis. 5G ditolak tetapi LTE diterima, atau sebaliknya.",
                   discriminatingEvidence: "Percobaan terpisah LTE-only vs 5G pada PLMN sama memberi hasil berbeda.",
                   alternatives: [.bandOrDevice, .partnerRestriction]),
        Hypothesis(id: .imsiRoamingProvisioning,
                   title: "IMSI belum terprovisioning untuk roaming",
                   layer: .homeProvisioning,
                   summary: "IMSI ada dan mungkin valid untuk IMS, tetapi profil roaming-nya di HSS belum dibuat/diaktifkan.",
                   discriminatingEvidence: "Hanya konfirmasi support/HSS. VoWiFi berhasil TIDAK membuktikan provisioning roaming IMSI normal — itu hanya membuktikan autentikasi IMS via Wi-Fi.",
                   alternatives: [.provisioningInconsistency, .roamingAuthorizationBar]),
        Hypothesis(id: .imsCredentialFailure,
                   title: "Kegagalan kredensial/autentikasi IMS",
                   layer: .ims,
                   summary: "Autentikasi IMS (EAP-AKA via ePDG) gagal sehingga VoWiFi tidak jalan.",
                   discriminatingEvidence: "Hasil tes Wi-Fi Calling itu sendiri. Berhasil = hipotesis ini gugur untuk jalur IMS via Wi-Fi saja.",
                   alternatives: [.imsiRoamingProvisioning]),
        Hypothesis(id: .planWithoutRoaming,
                   title: "Plan tanpa roaming internasional",
                   layer: .policy,
                   summary: "Plan aktif tidak mencakup roaming di Indonesia (mis. plan domestik AS saja).",
                   discriminatingEvidence: "Nama plan persis dari akun Fi. Ini dicek pertama karena gejalanya identik dan murah dibuktikan.",
                   alternatives: [.roamingAuthorizationBar]),
        Hypothesis(id: .bandOrDevice,
                   title: "Band / perangkat",
                   layer: .device,
                   summary: "Band operator tidak didukung perangkat atau tidak ada sel cocok (reject #15).",
                   discriminatingEvidence: "Operator tidak muncul di daftar manual, atau reject #15, atau hasil berubah antar lokasi.",
                   alternatives: [.ratRestriction]),
        Hypothesis(id: .apnConfiguration,
                   title: "APN salah",
                   layer: .configuration,
                   summary: "APN menentukan sesi data sesudah attach; APN salah tidak menyebabkan SOS karena APN dipakai sesudah registrasi diterima.",
                   discriminatingEvidence: "SOS/No Service = belum registrasi, jadi APN bukan penyebab SOS. APN relevan hanya bila sudah Registered tetapi data mati.",
                   alternatives: [.carrierBundle]),
        Hypothesis(id: .carrierBundle,
                   title: "Carrier bundle lokal",
                   layer: .configuration,
                   summary: "Flag lokal carrier bundle iPhone ikut menghalangi fitur/registrasi.",
                   discriminatingEvidence: "Swap bundle Apple-signed kompatibel mengubah hasil tes operator yang identik; tidak berubah = hipotesis gugur.",
                   alternatives: [.apnConfiguration, .ratRestriction])
    ]

    static func hypothesis(_ id: HypothesisID) -> Hypothesis {
        hypotheses.first { $0.id == id } ?? hypotheses[0]
    }

    // EMM reject causes (TS 24.301) yang relevan + pemetaan Diameter (TS 29.272).
    struct RejectCause: Identifiable {
        let code: Int
        let name: String
        let layer: FailureLayer
        let meaningID: String
        let diameterMapping: String
        var id: Int { code }
    }

    static let rejectCauses: [RejectCause] = [
        RejectCause(code: 11, name: "PLMN not allowed", layer: .homeProvisioning,
                    meaningID: "PLMN dipilih tidak diizinkan untuk subscription ini; UE menulis PLMN ke FPLMN (TS 23.122).",
                    diameterMapping: "Sering dari 5004 DIAMETER_ERROR_ROAMING_NOT_ALLOWED pada ULR (TS 29.272)."),
        RejectCause(code: 13, name: "Roaming not allowed in this tracking area", layer: .homeProvisioning,
                    meaningID: "Roaming ditolak di tracking area ini; otorisasi roaming subscription belum aktif untuk area/negara ini.",
                    diameterMapping: "5421 DIAMETER_ERROR_RAT_NOT_ALLOWED / roaming restriction pada ULA."),
        RejectCause(code: 15, name: "No suitable cells in tracking area", layer: .radio,
                    meaningID: "Tidak ada sel cocok (band/teknologi) di area ini; masalah radio, bukan izin.",
                    diameterMapping: "Bukan dari HSS; keputusan MME/RAN visited."),
        RejectCause(code: 17, name: "Network failure", layer: .visitedNetwork,
                    meaningID: "Kegagalan jaringan sementara; ulangi percobaan sebelum menyimpulkan.",
                    diameterMapping: "Bisa dari timeout Diameter AIR/ULR atau kegagalan MME."),
        RejectCause(code: 8, name: "EPS services and non-EPS services not allowed", layer: .homeProvisioning,
                    meaningID: "Subscription tidak dikenal/tidak diizinkan layanan EPS.",
                    diameterMapping: "5001 DIAMETER_ERROR_USER_UNKNOWN pada AIR/ULR."),
        RejectCause(code: 7, name: "EPS services not allowed", layer: .homeProvisioning,
                    meaningID: "Layanan EPS tidak diizinkan untuk subscription ini.",
                    diameterMapping: "5420 DIAMETER_ERROR_UNKNOWN_EPS_SUBSCRIPTION.")
    ]

    static func rejectCause(code: Int) -> RejectCause? {
        rejectCauses.first { $0.code == code }
    }

    static func parseRejectCause(_ text: String) -> RejectCause? {
        let digits = text.filter { $0.isNumber }
        guard let code = Int(digits) else { return nil }
        return rejectCause(code: code)
    }

    struct ProtocolStep: Identifiable {
        let order: Int
        let name: String
        let detail: String
        var id: Int { order }
    }

    static let attachProcedure: [ProtocolStep] = [
        ProtocolStep(order: 1, name: "PLMN selection (TS 23.122)",
                     detail: "UE memilih PLMN dari daftar manual/otomatis, menghormati FPLMN dan preferred list di SIM."),
        ProtocolStep(order: 2, name: "Attach Request (TS 24.301)",
                     detail: "UE mengirim Attach Request ke MME visited dengan IMSI/GUTI dan kemampuan RAT."),
        ProtocolStep(order: 3, name: "AIR/AIA (TS 29.272)",
                     detail: "MME meminta vektor autentikasi ke HSS home (Diameter S6a); AKA membuktikan SIM."),
        ProtocolStep(order: 4, name: "ULR/ULA (TS 29.272)",
                     detail: "MME mendaftarkan lokasi; HSS menjawab profil subscription atau error, mis. 5004 roaming not allowed."),
        ProtocolStep(order: 5, name: "Attach Accept / Reject (TS 24.301)",
                     detail: "MME memetakan jawaban HSS menjadi Attach Accept atau EMM reject cause (#11/#13/#15/#17).")
    ]

    /// Panel jujur ketersediaan data di iOS publik.
    static let availableData: [String] = [
        "Nama carrier, MCC/MNC, kode ISO (bila iOS menampilkannya)",
        "Radio access technology yang sedang dipakai path seluler",
        "Status path jaringan (Wi-Fi/seluler) via NWPathMonitor",
        "Status data seluler untuk app (CTCellularData)",
        "Observasi manual: hasil manual PLMN, label Forbidden, SOS/No Service",
        "Field Test manual: serving PLMN, band, RSRP bila tampil"
    ]
    static let unavailableData: [String] = [
        "IMSI, Ki, isi profil eSIM",
        "EF_FPLMN / daftar PLMN terlarang di SIM",
        "NAS EMM reject cause secara programatik",
        "TAC, Cell ID, EARFCN, RSRQ, SINR secara programatik",
        "Status subscription di HSS/UDM, Diameter AIR/ULR",
        "Alasan internal penolakan dari jaringan"
    ]
}
