import Foundation

// MARK: - Intelligence Decision Engine (evidence-driven)
//
// Aturan keras:
// - Tiap perubahan skor menunjuk bukti spesifik (entri eksperimen + timestamp
//   WIB, atau input kasus yang dinyatakan pengguna).
// - Hipotesis tanpa bukti pendukung/penentang = "belum teruji", skor dasar
//   tidak ditampilkan sebagai keyakinan.
// - Wi-Fi Calling berhasil HANYA bukti autentikasi IMS via Wi-Fi berfungsi.
//   Ia mengeliminasi hipotesis kegagalan kredensial IMS, dan TIDAK
//   mengeliminasi/melemahkan hipotesis provisioning roaming / IMSI roaming /
//   roaming authorization / provisioning inconsistency.
// - Diagnosis pasti hanya bila bukti cukup; selain itu engine menyebut
//   eksperimen berikutnya dengan information gain tertinggi.

struct ScoreAdjustment: Identifiable, Equatable {
    var id: String { "\(hypothesis.rawValue)|\(evidenceRef)|\(delta)" }
    let hypothesis: HypothesisID
    let delta: Int
    let reason: String
    let evidenceRef: String   // mis. "Entri 510-10 LTE 2026-12-27 06:10:00 WIB"
    let eliminates: Bool
}

enum HypothesisState: String {
    case untested = "Belum teruji"
    case supported = "Didukung bukti"
    case weakened = "Dilemahkan bukti"
    case eliminated = "Tereliminasi bukti"
}

struct HypothesisAssessment: Identifiable {
    let hypothesis: Hypothesis
    let baseScore: Int
    let adjustments: [ScoreAdjustment]
    var id: HypothesisID { hypothesis.id }
    var score: Int {
        if state == .eliminated { return 0 }
        return max(0, min(100, baseScore + adjustments.reduce(0) { $0 + $1.delta }))
    }
    var state: HypothesisState {
        if adjustments.contains(where: { $0.eliminates }) { return .eliminated }
        if adjustments.isEmpty { return .untested }
        let net = adjustments.reduce(0) { $0 + $1.delta }
        return net >= 0 ? .supported : .weakened
    }
}

struct NextExperiment: Equatable {
    let title: String
    let reason: String
    let informationGain: String
}

struct DecisionResult {
    let assessments: [HypothesisAssessment]  // terurut skor desc, tereliminasi di bawah
    let adjustments: [ScoreAdjustment]
    let diagnosis: String
    let diagnosisIsConclusive: Bool
    let nextExperiment: NextExperiment
    let evidenceCount: Int
}

enum DecisionEngine {
    /// Skor dasar hanya prior lemah; tanpa bukti state = belum teruji.
    static let baseScores: [HypothesisID: Int] = [
        .roamingAuthorizationBar: 30, .provisioningInconsistency: 25,
        .fplmnLock: 15, .steeringOfRoaming: 10, .partnerRestriction: 15,
        .entitlementMismatch: 20, .ratRestriction: 10,
        .imsiRoamingProvisioning: 20, .imsCredentialFailure: 10,
        .planWithoutRoaming: 15, .bandOrDevice: 10,
        .apnConfiguration: 10, .carrierBundle: 10
    ]

    static func evaluate(inputs: CaseInputs, entries: [ExperimentEntry]) -> DecisionResult {
        var adj: [ScoreAdjustment] = []
        func add(_ h: HypothesisID, _ delta: Int, _ reason: String,
                 _ ref: String, eliminates: Bool = false) {
            adj.append(ScoreAdjustment(hypothesis: h, delta: delta, reason: reason,
                                       evidenceRef: ref, eliminates: eliminates))
        }
        func ref(_ e: ExperimentEntry) -> String {
            "Entri \(e.plmnCode) \(e.operatorName) \(e.ratMode.rawValue) \(WIBTime.string(e.timestamp))"
        }
        let rejected: [NetworkTestResult] = [.sosRemains, .noService, .rejected]
        let lteEntries = entries.filter { $0.ratMode == .lteOnly }
        let fiveGEntries = entries.filter { $0.ratMode != .lteOnly }
        let connected = entries.filter { $0.result == .connected }
        let partnerCodes = Set(TargetPLMN.targets.map { $0.code })
        let lteRejectedPartners = Set(lteEntries.filter {
            partnerCodes.contains($0.plmnCode) && rejected.contains($0.result)
        }.map { $0.plmnCode })

        // --- Input kasus ---
        if inputs.planRoaming == .notIncluded {
            add(.planWithoutRoaming, 70, "Plan dinyatakan tidak termasuk roaming internasional.",
                "Input kasus: plan \(inputs.planName.isEmpty ? "(tanpa nama)" : inputs.planName)")
        } else if inputs.planRoaming == .included {
            add(.planWithoutRoaming, -60, "Plan dinyatakan termasuk roaming internasional.",
                "Input kasus: plan \(inputs.planName.isEmpty ? "(tanpa nama)" : inputs.planName)",
                eliminates: true)
        }

        // VoWiFi: HANYA jalur autentikasi IMS via Wi-Fi.
        if inputs.voWiFi == .success {
            add(.imsCredentialFailure, -60,
                "Wi-Fi Calling berhasil membuktikan autentikasi IMS via Wi-Fi berfungsi; hipotesis kegagalan kredensial IMS gugur untuk jalur itu saja. Ini tidak membuktikan provisioning roaming/IMSI normal.",
                "Input kasus: Wi-Fi Calling berhasil", eliminates: true)
        } else if inputs.voWiFi == .failed {
            add(.imsCredentialFailure, 35, "Wi-Fi Calling gagal; autentikasi IMS via Wi-Fi bermasalah.",
                "Input kasus: Wi-Fi Calling gagal")
            add(.imsiRoamingProvisioning, 10,
                "VoWiFi gagal ikut menaikkan dugaan provisioning subscription, tetapi belum membedakannya dari masalah IMS saja.",
                "Input kasus: Wi-Fi Calling gagal")
        }

        // SOS = belum registrasi; APN dipakai sesudah attach.
        if inputs.cellularObservation == .sos || inputs.cellularObservation == .noService {
            add(.apnConfiguration, -60,
                "Status \(inputs.cellularObservation.label) berarti belum ada registrasi; APN baru dipakai sesudah attach diterima, jadi APN bukan penyebab SOS.",
                "Input kasus: cellular \(inputs.cellularObservation.label)", eliminates: true)
        }

        if !inputs.firstUseInUS {
            add(.roamingAuthorizationBar, 15,
                "First-use di AS belum pernah dilakukan, syarat yang dinyatakan Google untuk roaming; ini prior kebijakan, bukan bukti penolakan HSS.",
                "Input kasus: belum first-use AS")
        }

        if inputs.bundleSwapTestedNoChange {
            add(.carrierBundle, -60,
                "Swap bundle kompatibel sudah dites dan hasil operator tidak berubah.",
                "Input kasus: bundle swap tanpa perubahan", eliminates: true)
        }

        // --- Bukti entri eksperimen ---
        for e in entries where e.forbiddenLabelSeen {
            add(.fplmnLock, 25, "Label Forbidden terlihat pada operator ini di daftar manual; indikasi FPLMN (isi EF_FPLMN tidak bisa dibaca dari iOS).", ref(e))
        }
        for e in entries {
            if let cause = KnowledgeEngine.parseRejectCause(e.rejectCause) {
                switch cause.code {
                case 11:
                    add(.fplmnLock, 20, "Reject #11 PLMN not allowed menulis PLMN ke FPLMN.", ref(e))
                    add(.partnerRestriction, 10, "Reject #11 pada partner ini.", ref(e))
                    add(.roamingAuthorizationBar, 10, "Reject #11 konsisten dengan roaming tidak diizinkan sisi home.", ref(e))
                case 13:
                    add(.roamingAuthorizationBar, 20, "Reject #13 roaming not allowed in this tracking area.", ref(e))
                    add(.entitlementMismatch, 15, "Reject #13 konsisten dengan entitlement roaming belum aktif di subscription.", ref(e))
                    add(.provisioningInconsistency, 10, "Reject #13 juga konsisten dengan mismatch backend↔HSS; belum membedakan keduanya.", ref(e))
                case 15:
                    add(.bandOrDevice, 30, "Reject #15 no suitable cells; masalah radio/band.", ref(e))
                    add(.ratRestriction, 15, "Reject #15 bisa terkait RAT yang dipilih.", ref(e))
                case 17:
                    add(.partnerRestriction, 5, "Reject #17 network failure; sementara, perlu pengulangan terarah.", ref(e))
                case 7, 8:
                    add(.imsiRoamingProvisioning, 25, "Reject #\(cause.code) subscription EPS tidak dikenal/tidak diizinkan.", ref(e))
                    add(.provisioningInconsistency, 15, "Reject #\(cause.code) konsisten dengan subscription HSS belum benar.", ref(e))
                default:
                    break
                }
            }
            if e.result == .notListed {
                add(.bandOrDevice, 20, "Operator tidak muncul di daftar manual di lokasi ini.", ref(e))
            }
        }

        // Semua partner ditolak di LTE (konfigurasi pembanding paling bersih).
        if lteRejectedPartners.count == partnerCodes.count {
            let refs = lteEntries.filter { partnerCodes.contains($0.plmnCode) }
                .map { ref($0) }.joined(separator: "; ")
            add(.roamingAuthorizationBar, 20, "Ketiga partner (510-10/510-11/510-01) ditolak pada LTE; penolakan merata, bukan partner tunggal.", refs)
            add(.provisioningInconsistency, 15, "Penolakan merata juga konsisten dengan mismatch provisioning; bukti ini belum membedakannya dari bar kebijakan.", refs)
            add(.partnerRestriction, -25, "Semua partner ditolak, jadi bukan restriksi satu partner.", refs)
            add(.steeringOfRoaming, -15, "Steering biasanya menyisakan partner pilihan; semua ditolak melemahkannya.", refs)
            add(.bandOrDevice, -20, "Tiga operator berbeda semua menjawab penolakan; bukan band satu operator.", refs)
        }

        // Ada yang terhubung: bar merata gugur.
        for e in connected {
            add(.roamingAuthorizationBar, -60, "Registrasi berhasil di partner ini; bar roaming merata tidak ada.", ref(e), eliminates: true)
            add(.planWithoutRoaming, -60, "Registrasi roaming berhasil; plan terbukti mencakup roaming.", ref(e), eliminates: true)
            add(.imsiRoamingProvisioning, -40, "Registrasi roaming berhasil; IMSI terprovisioning roaming untuk partner ini.", ref(e), eliminates: true)
        }
        // Partner hasil berbeda pada RAT sama.
        let lteConnected = Set(lteEntries.filter { $0.result == .connected }.map { $0.plmnCode })
        if !lteConnected.isEmpty && !lteRejectedPartners.isEmpty {
            add(.partnerRestriction, 25, "Hasil LTE berbeda antar partner: ada yang terhubung, ada yang ditolak.",
                lteEntries.map { ref($0) }.joined(separator: "; "))
            add(.steeringOfRoaming, 15, "Pola partner diterima/ditolak konsisten dengan steering.",
                lteEntries.map { ref($0) }.joined(separator: "; "))
        }

        // LTE vs 5G pada PLMN sama.
        for plmn in partnerCodes {
            let lte = lteEntries.filter { $0.plmnCode == plmn }
            let fg = fiveGEntries.filter { $0.plmnCode == plmn }
            guard !lte.isEmpty, !fg.isEmpty else { continue }
            let lteOK = lte.contains { $0.result == .connected }
            let fgOK = fg.contains { $0.result == .connected }
            let refs = (lte + fg).map { ref($0) }.joined(separator: "; ")
            if lteOK != fgOK {
                add(.ratRestriction, 35, "Hasil LTE dan 5G berbeda pada PLMN \(plmn) yang sama.", refs)
            } else if !lteOK && !fgOK {
                add(.ratRestriction, -25, "LTE dan 5G sama-sama ditolak pada PLMN \(plmn); bukan restriksi satu RAT.", refs)
            }
        }

        let assessments = KnowledgeEngine.hypotheses.map { h in
            HypothesisAssessment(hypothesis: h,
                                 baseScore: baseScores[h.id] ?? 10,
                                 adjustments: adj.filter { $0.hypothesis == h.id })
        }.sorted {
            if ($0.state == .eliminated) != ($1.state == .eliminated) {
                return $1.state == .eliminated
            }
            return $0.score > $1.score
        }

        let next = recommendNext(inputs: inputs, entries: entries,
                                 lteRejectedPartners: lteRejectedPartners,
                                 connected: connected)
        let (diagnosis, conclusive) = diagnose(inputs: inputs, entries: entries,
                                               assessments: assessments,
                                               lteRejectedPartners: lteRejectedPartners)
        return DecisionResult(assessments: assessments, adjustments: adj,
                              diagnosis: diagnosis, diagnosisIsConclusive: conclusive,
                              nextExperiment: next, evidenceCount: adj.count)
    }

    private static func diagnose(inputs: CaseInputs, entries: [ExperimentEntry],
                                 assessments: [HypothesisAssessment],
                                 lteRejectedPartners: Set<String>) -> (String, Bool) {
        if inputs.planRoaming == .notIncluded {
            return ("Plan tidak termasuk roaming internasional — itu penjelasan yang cukup untuk SOS, dan harus dibereskan di level plan dulu.", true)
        }
        if entries.contains(where: { $0.result == .connected }) {
            return ("Registrasi roaming terbukti bisa di minimal satu partner. Masalah menyempit ke partner/RAT/konfigurasi, bukan bar roaming merata.", true)
        }
        if lteRejectedPartners.count == 3 {
            return ("Ketiga partner ditolak pada LTE: penolakan ada di sisi otorisasi/provisioning home, bukan APN/band/partner tunggal. Bukti perangkat tidak bisa membedakan roaming authorization bar (first-use AS) dari provisioning inconsistency backend↔HSS — pembedanya hanya jawaban support/HSS atau perubahan sesudah re-provision.", false)
        }
        let top = assessments.first { $0.state == .supported }
        if let top, top.score >= 70 {
            return ("Hipotesis terkuat saat ini: \(top.hypothesis.title) (skor \(top.score), \(top.adjustments.count) bukti). Belum konklusif tanpa eksperimen pembeda.", false)
        }
        return ("Data belum cukup untuk diagnosis. Selesaikan eksperimen berikutnya dulu; hipotesis tanpa bukti tetap belum teruji.", false)
    }

    /// Rekomendasi adaptif: berubah mengikuti hasil aktual.
    static func recommendNext(inputs: CaseInputs, entries: [ExperimentEntry],
                              lteRejectedPartners: Set<String>,
                              connected: [ExperimentEntry]) -> NextExperiment {
        if inputs.planRoaming == .unknown {
            return NextExperiment(title: "Pastikan nama plan persis + cakupan roamingnya",
                                  reason: "Plan tanpa roaming gejalanya identik dengan bar HSS, dan ini paling murah dibuktikan dari akun Fi.",
                                  informationGain: "Mengeliminasi atau mengonfirmasi satu hipotesis utuh tanpa tes jaringan.")
        }
        let testedLTE = Set(entries.filter { $0.ratMode == .lteOnly }.map { $0.plmnCode })
        let missing = TargetPLMN.targets.filter { !testedLTE.contains($0.code) }
        if let first = missing.first {
            return NextExperiment(title: "Manual PLMN LTE: \(first.code) \(first.operatorName)",
                                  reason: "Baseline LTE ketiga partner belum lengkap; penolakan merata vs partner tunggal belum bisa dibedakan.",
                                  informationGain: "Membedakan penolakan merata (home) dari restriksi partner/steering.")
        }
        if connected.isEmpty {
            let tested5G = Set(entries.filter { $0.ratMode != .lteOnly }.map { $0.plmnCode })
            if let plmn = TargetPLMN.targets.first(where: { !tested5G.contains($0.code) }) {
                return NextExperiment(title: "Perbandingan 5G: \(plmn.code) \(plmn.operatorName)",
                                      reason: "LTE ketiga partner sudah dites; RAT restriction belum teruji tanpa percobaan 5G terpisah pada PLMN yang sama.",
                                      informationGain: "Menguji hipotesis RAT restriction secara langsung.")
            }
            if entries.allSatisfy({ $0.rejectCause.isEmpty }) {
                return NextExperiment(title: "Field Test saat manual PLMN (catat reject cause bila tampil)",
                                      reason: "Reject cause #11/#13/#15 membedakan lapis penolakan; iOS tidak selalu menampilkannya, catat apa adanya.",
                                      informationGain: "Satu kode bisa memisahkan izin roaming dari masalah radio.")
            }
            return NextExperiment(title: "Eskalasi support Fi: bedakan roaming authorization vs provisioning inconsistency",
                                  reason: "Bukti perangkat sudah lengkap (3 partner LTE + 5G + Field Test) dan tetap ditolak; pembeda dua hipotesis teratas hanya ada di sisi HSS/support.",
                                  informationGain: "Jawaban support + re-provision/refresh adalah satu-satunya eksperimen pembeda yang tersisa dari Indonesia.")
        }
        return NextExperiment(title: "Kunci konfigurasi yang terhubung, tes data + VoLTE",
                              reason: "Ada partner yang menerima registrasi; verifikasi sesi data (APN) dan suara pada konfigurasi itu sebelum mengubah apa pun.",
                              informationGain: "Memisahkan masalah registrasi dari masalah sesi data/IMS.")
    }
}
