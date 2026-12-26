import SwiftUI
import Combine
import UIKit

// MARK: - UI Investigation Engine (bagian 1)
// Semua angka live berasal dari API publik / catatan pengguna. Panel
// "tidak tersedia" eksplisit supaya tidak ada klaim baseband/HSS palsu.

struct EngineHomeView: View {
    @EnvironmentObject private var store: InvestigationStore

    var body: some View {
        NavigationStack {
            List {
                Section("Investigation Engine v4") {
                    Text(store.decision.diagnosis)
                        .font(.footnote)
                    Label("Berikutnya: \(store.decision.nextExperiment.title)",
                          systemImage: "arrow.right.circle")
                        .font(.footnote).bold()
                }
                Section("Modul") {
                    NavigationLink("Live Cellular Dashboard") { LiveDashboardView() }
                    NavigationLink("eSIM Status") { ESIMStatusView() }
                    NavigationLink("Network Registration Monitor") { RegistrationMonitorView() }
                    NavigationLink("PLMN Explorer — asisten tes 510-10/11/01") { PLMNExplorerView() }
                    NavigationLink("LTE/5G Comparison") { LTE5GComparisonView() }
                    NavigationLink("Roaming Diagnosis (Decision Engine)") { RoamingDiagnosisView() }
                    NavigationLink("Experiment History + Compare + Export") { ExperimentHistoryView() }
                    NavigationLink("Support Ticket Generator") { SupportTicketView() }
                    NavigationLink("Technical Evidence Report") { EvidenceReportView() }
                }
                Section {
                    HonestLimitBanner()
                }
            }
            .navigationTitle("Fi Engine")
        }
    }
}

struct LiveDashboardView: View {
    @EnvironmentObject private var store: InvestigationStore
    @StateObject private var diagnosis = DiagnosisService()
    @State private var collecting = false

    var body: some View {
        List {
            Section("Live (API publik iOS)") {
                row("Path", diagnosis.snapshot.pathStatus)
                row("Wi-Fi / Seluler", "\(diagnosis.snapshot.usesWiFi ? "Wi-Fi" : "—") / \(diagnosis.snapshot.usesCellular ? "seluler" : "—")")
                row("Carrier", diagnosis.snapshot.carrierName ?? "tidak tersedia dari API publik")
                row("MCC/MNC", "\(diagnosis.snapshot.mobileCountryCode ?? "—")/\(diagnosis.snapshot.mobileNetworkCode ?? "—")")
                row("RAT", diagnosis.snapshot.radioAccessTechnology ?? "tidak tersedia dari API publik")
                row("Data seluler app", diagnosis.snapshot.cellularDataState)
                Button {
                    collecting = true
                    Task {
                        await store.collectBaseline(diagnosis: diagnosis)
                        collecting = false
                    }
                } label: {
                    Label(collecting ? "Mengumpulkan…" : "Kumpulkan baseline sekarang",
                          systemImage: "camera.metering.spot")
                }
                .disabled(collecting)
            }
            Section("Baseline tersimpan (\(store.baselines.count))") {
                if store.baselines.isEmpty {
                    Text("Belum ada baseline.").font(.footnote)
                }
                ForEach(Array(store.baselines.enumerated()), id: \.element.id) { index, baseline in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(WIBTime.string(baseline.timestamp)).font(.subheadline).bold()
                        Text("Carrier \(baseline.carrierName.isEmpty ? "—" : baseline.carrierName) · RAT \(baseline.radioAccessTechnology.isEmpty ? "—" : baseline.radioAccessTechnology) · bundle \(baseline.carrierBundleVersion.isEmpty ? "—" : baseline.carrierBundleVersion) · APN \(baseline.apn.isEmpty ? "—" : baseline.apn)")
                            .font(.caption)
                        if index + 1 < store.baselines.count {
                            let changes = baseline.diff(against: store.baselines[index + 1])
                            Text(changes.isEmpty ? "Tidak ada perubahan dari baseline sebelumnya."
                                                 : "Perubahan: \(changes.joined(separator: "; "))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Live Dashboard")
        .toolbar {
            Button("Refresh") { diagnosis.refresh() }
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }.font(.footnote)
    }
}

struct ESIMStatusView: View {
    @EnvironmentObject private var store: InvestigationStore
    @StateObject private var diagnosis = DiagnosisService()

    var body: some View {
        Form {
            Section("Input kasus (dinyatakan pengguna)") {
                TextField("Nama plan persis", text: $store.inputs.planName)
                Picker("Cakupan roaming plan", selection: $store.inputs.planRoaming) {
                    ForEach(PlanRoamingStatus.allCases) { Text($0.label).tag($0) }
                }
                TextField("Status aktivasi", text: $store.inputs.activationStatus)
                TextField("Status eSIM", text: $store.inputs.esimStatus)
                Picker("Wi-Fi Calling", selection: $store.inputs.voWiFi) {
                    ForEach(VoWiFiStatus.allCases) { Text($0.label).tag($0) }
                }
                Text("Wi-Fi Calling berhasil hanya bukti autentikasi IMS via Wi-Fi; bukan bukti provisioning roaming/IMSI normal.")
                    .font(.caption).foregroundStyle(.secondary)
                Picker("Cellular teramati", selection: $store.inputs.cellularObservation) {
                    ForEach(RegistrationObservation.allCases) { Text($0.label).tag($0) }
                }
                Toggle("First-use di AS sudah dilakukan", isOn: $store.inputs.firstUseInUS)
                TextField("Carrier bundle version (About > Carrier)", text: $store.inputs.carrierBundleVersion)
                TextField("APN saat ini", text: $store.inputs.apnCurrent)
                Toggle("Swap bundle dites, hasil tidak berubah", isOn: $store.inputs.bundleSwapTestedNoChange)
            }
            Section("Tersedia dari API publik iOS") {
                Text("Carrier: \(diagnosis.snapshot.carrierName ?? "tidak ditampilkan iOS")").font(.footnote)
                Text("MCC/MNC: \(diagnosis.snapshot.mobileCountryCode ?? "—")/\(diagnosis.snapshot.mobileNetworkCode ?? "—")").font(.footnote)
                Text("RAT: \(diagnosis.snapshot.radioAccessTechnology ?? "—")").font(.footnote)
                ForEach(KnowledgeEngine.availableData, id: \.self) {
                    Label($0, systemImage: "checkmark.circle").font(.caption)
                }
            }
            Section("Tidak tersedia di iOS publik (tidak diklaim)") {
                ForEach(KnowledgeEngine.unavailableData, id: \.self) {
                    Label($0, systemImage: "xmark.circle").font(.caption)
                }
            }
        }
        .navigationTitle("eSIM Status")
    }
}

struct RegistrationMonitorView: View {
    @EnvironmentObject private var store: InvestigationStore
    @State private var detail = ""

    var body: some View {
        List {
            Section("Catat observasi cellular sekarang") {
                TextField("Detail (opsional)", text: $detail)
                ForEach(RegistrationObservation.allCases) { observation in
                    Button(observation.label) {
                        store.addTimeline(observation, detail: detail)
                        detail = ""
                    }
                }
                Text("App tidak bisa membaca status registrasi baseband; ini timeline observasi pengguna + perubahan path jaringan.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Timeline (\(store.timeline.count))") {
                ForEach(store.timeline) { event in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(event.observation.label) — \(WIBTime.string(event.timestamp))")
                            .font(.subheadline)
                        if !event.detail.isEmpty {
                            Text(event.detail).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section("Structured log") {
                ForEach(store.structuredLog.suffix(30).reversed()) { entry in
                    Text(entry.line).font(.caption2)
                }
            }
        }
        .navigationTitle("Registration Monitor")
    }
}

struct PLMNExplorerView: View {
    @EnvironmentObject private var store: InvestigationStore
    @State private var plmn = TargetPLMN.targets[0]
    @State private var ratMode: RATMode = .lteOnly
    @State private var result: NetworkTestResult = .sosRemains
    @State private var forbidden = false
    @State private var rejectCause = ""
    @State private var band = ""
    @State private var rsrp = ""
    @State private var tac = ""
    @State private var cellID = ""
    @State private var earfcn = ""
    @State private var rsrq = ""
    @State private var sinr = ""
    @State private var note = ""
    @State private var now = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var candidate: ExperimentEntry {
        ExperimentEntry(plmnCode: plmn.code, operatorName: plmn.operatorName,
                        ratMode: ratMode, result: result,
                        forbiddenLabelSeen: forbidden,
                        apn: store.inputs.apnCurrent,
                        carrierBundle: store.inputs.carrierBundleVersion)
    }

    var body: some View {
        Form {
            Section("Asisten tes manual PLMN") {
                Text("Settings > Cellular > line Fi > Network Selection > matikan Automatic > pilih operator. Tunggu 2–3 menit, lalu catat hasilnya di sini. App tidak mengubah eSIM/konfigurasi apa pun.")
                    .font(.caption)
                Picker("Operator", selection: $plmn) {
                    ForEach(TargetPLMN.targets) { Text("\($0.code) \($0.operatorName)").tag($0) }
                }
                Picker("Mode RAT", selection: $ratMode) {
                    ForEach(RATMode.allCases) { Text($0.rawValue).tag($0) }
                }
                if let started = store.draftStartedAt {
                    Text("Timer berjalan: \(NetworkSelectionTest.mmss(Int(now.timeIntervalSince(started))))")
                        .font(.headline).monospacedDigit()
                    Button("Batalkan timer", role: .destructive) { store.draftStartedAt = nil }
                } else {
                    Button("Mulai timer percobaan") { store.draftStartedAt = Date() }
                }
            }
            Section("Hasil + bukti") {
                Picker("Hasil", selection: $result) {
                    ForEach(NetworkTestResult.allCases) { Text($0.labelID).tag($0) }
                }
                Toggle("Label Forbidden terlihat", isOn: $forbidden)
                TextField("Reject cause Field Test (mis. #13, bila tampil)", text: $rejectCause)
                if let cause = KnowledgeEngine.parseRejectCause(rejectCause) {
                    Text("#\(cause.code) \(cause.name) — \(cause.meaningID)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                TextField("Band (Field Test, opsional)", text: $band)
                TextField("RSRP (opsional)", text: $rsrp)
                TextField("TAC (opsional)", text: $tac)
                TextField("Cell ID (opsional)", text: $cellID)
                TextField("EARFCN (opsional)", text: $earfcn)
                TextField("RSRQ (opsional)", text: $rsrq)
                TextField("SINR (opsional)", text: $sinr)
                TextField("Catatan", text: $note)
            }
            if let warning = store.duplicateWarning(for: candidate) {
                Section("Peringatan anti pengulangan") {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            Section {
                Button("Simpan entri eksperimen") { save() }
                    .font(.headline)
            }
            Section("Status bukti per operator (LTE)") {
                ForEach(TargetPLMN.targets) { target in
                    let lte = store.entries.filter { $0.plmnCode == target.code && $0.ratMode == .lteOnly }
                    HStack {
                        Text("\(target.code) \(target.operatorName)")
                        Spacer()
                        Text(lte.isEmpty ? "belum dites" : "\(lte.count)×, terakhir \(lte[0].result.labelID)")
                            .foregroundStyle(lte.isEmpty ? .orange : .secondary)
                    }.font(.footnote)
                }
            }
        }
        .navigationTitle("PLMN Explorer")
        .onReceive(ticker) { now = $0 }
    }

    private func save() {
        var entry = candidate
        entry.timestamp = Date()
        if let started = store.draftStartedAt {
            entry.durationSeconds = max(0, Int(Date().timeIntervalSince(started)))
        }
        entry.rejectCause = rejectCause
        entry.band = band; entry.rsrp = rsrp; entry.tac = tac
        entry.cellID = cellID; entry.earfcn = earfcn
        entry.rsrq = rsrq; entry.sinr = sinr; entry.note = note
        store.addEntry(entry)
        store.draftStartedAt = nil
        rejectCause = ""; band = ""; rsrp = ""; tac = ""; cellID = ""
        earfcn = ""; rsrq = ""; sinr = ""; note = ""; forbidden = false
    }
}
