import SwiftUI
import UIKit

// MARK: - UI Investigation Engine (bagian 2)

struct LTE5GComparisonView: View {
    @EnvironmentObject private var store: InvestigationStore

    var body: some View {
        List {
            Section("Per PLMN: LTE vs 5G (percobaan terpisah)") {
                ForEach(TargetPLMN.targets) { plmn in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(plmn.code) \(plmn.operatorName)").font(.headline)
                        Text("LTE: \(summary(plmn.code, lte: true))").font(.footnote)
                        Text("5G: \(summary(plmn.code, lte: false))").font(.footnote)
                        Text(verdict(plmn.code)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Cara tes yang sah dibandingkan") {
                Text("PLMN sama, APN sama, bundle sama, lokasi sama; yang berubah hanya mode RAT di Settings (LTE vs 5G Auto/On). Catat tiap percobaan sebagai entri terpisah di PLMN Explorer.")
                    .font(.caption)
            }
        }
        .navigationTitle("LTE/5G Comparison")
    }

    private func entries(_ code: String, lte: Bool) -> [ExperimentEntry] {
        store.entries.filter { $0.plmnCode == code && ($0.ratMode == .lteOnly) == lte }
    }
    private func summary(_ code: String, lte: Bool) -> String {
        let list = entries(code, lte: lte)
        guard let last = list.first else { return "belum dites" }
        return "\(list.count)×, terakhir \(last.result.labelID) (\(WIBTime.string(last.timestamp)))"
    }
    private func verdict(_ code: String) -> String {
        let lte = entries(code, lte: true)
        let fg = entries(code, lte: false)
        if lte.isEmpty || fg.isEmpty { return "Belum bisa dibandingkan: satu sisi belum dites." }
        let lteOK = lte.contains { $0.result == .connected }
        let fgOK = fg.contains { $0.result == .connected }
        if lteOK != fgOK { return "Hasil berbeda antar RAT: bukti RAT restriction menguat." }
        if !lteOK && !fgOK { return "Sama-sama ditolak: bukan restriksi satu RAT." }
        return "Sama-sama terhubung."
    }
}

struct RoamingDiagnosisView: View {
    @EnvironmentObject private var store: InvestigationStore

    var body: some View {
        let decision = store.decision
        List {
            Section("Diagnosis (\(decision.diagnosisIsConclusive ? "konklusif" : "belum konklusif"))") {
                Text(decision.diagnosis).font(.footnote)
                Text("Total penyesuaian berbasis bukti: \(decision.evidenceCount). Hipotesis tanpa bukti = belum teruji, bukan keyakinan.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Eksperimen berikutnya (information gain tertinggi)") {
                Text(decision.nextExperiment.title).font(.headline)
                Text(decision.nextExperiment.reason).font(.footnote)
                Text(decision.nextExperiment.informationGain)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Hipotesis") {
                ForEach(decision.assessments) { assessment in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(assessment.hypothesis.title).font(.subheadline).bold()
                            Spacer()
                            Text("\(assessment.score)").font(.headline).monospacedDigit()
                        }
                        Text("\(assessment.state.rawValue) · lapis \(assessment.hypothesis.layer.rawValue) · \(assessment.adjustments.count) bukti")
                            .font(.caption).foregroundStyle(.secondary)
                        ProgressView(value: Double(assessment.score), total: 100)
                        Text(assessment.hypothesis.summary).font(.caption)
                        Text("Pembeda: \(assessment.hypothesis.discriminatingEvidence)")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(assessment.adjustments) { adj in
                            Text("\(adj.delta >= 0 ? "+" : "")\(adj.delta) \(adj.reason) [\(adj.evidenceRef)]")
                                .font(.caption2)
                                .foregroundStyle(adj.eliminates ? .red : .primary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            Section("Protokol attach (knowledge engine)") {
                ForEach(KnowledgeEngine.attachProcedure) { step in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(step.order). \(step.name)").font(.subheadline).bold()
                        Text(step.detail).font(.caption)
                    }
                }
            }
        }
        .navigationTitle("Roaming Diagnosis")
    }
}

struct ExperimentHistoryView: View {
    @EnvironmentObject private var store: InvestigationStore
    @State private var selected: [UUID] = []
    @State private var shareItems: [Any] = []
    @State private var showingShare = false

    var body: some View {
        List {
            Section("Export") {
                HStack {
                    Button("JSON") { share(kind: "json") }
                    Button("CSV") { share(kind: "csv") }
                    Button("TXT") { share(kind: "txt") }
                }
                Text("Pilih 2 entri untuk dibandingkan (ketuk lingkaran).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if selected.count == 2,
               let a = store.entries.first(where: { $0.id == selected[0] }),
               let b = store.entries.first(where: { $0.id == selected[1] }) {
                Section("Perbandingan") {
                    ForEach(InvestigationStore.compare(a, b), id: \.self) {
                        Text($0).font(.caption).monospaced()
                    }
                }
            }
            Section("Riwayat (\(store.entries.count))") {
                ForEach(store.entries) { entry in
                    HStack(alignment: .top) {
                        Button {
                            toggle(entry.id)
                        } label: {
                            Image(systemName: selected.contains(entry.id)
                                  ? "checkmark.circle.fill" : "circle")
                        }
                        .buttonStyle(.plain)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(entry.plmnCode) \(entry.operatorName) · \(entry.ratMode.rawValue) → \(entry.result.labelID)")
                                .font(.subheadline)
                            Text("\(WIBTime.string(entry.timestamp))\(entry.forbiddenLabelSeen ? " · Forbidden" : "")\(entry.rejectCause.isEmpty ? "" : " · reject \(entry.rejectCause)")")
                                .font(.caption).foregroundStyle(.secondary)
                            if !entry.note.isEmpty {
                                Text(entry.note).font(.caption)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets { store.deleteEntry(store.entries[index]) }
                }
            }
        }
        .navigationTitle("Experiment History")
        .sheet(isPresented: $showingShare) { ShareSheet(items: shareItems) }
    }

    private func toggle(_ id: UUID) {
        if selected.contains(id) {
            selected.removeAll { $0 == id }
        } else {
            selected.append(id)
            if selected.count > 2 { selected.removeFirst() }
        }
    }

    private func share(kind: String) {
        if let url = store.exportFile(kind: kind) {
            shareItems = [url]
            showingShare = true
        }
    }
}

struct SupportTicketView: View {
    @EnvironmentObject private var store: InvestigationStore
    @State private var shareItems: [Any] = []
    @State private var showingShare = false
    @State private var copied = false

    private var report: String {
        SupportEscalation.report(inputs: store.inputs,
                                 entries: store.entries,
                                 baselines: store.baselines,
                                 deviceModel: UIDevice.current.model,
                                 iosVersion: UIDevice.current.systemVersion)
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Button(copied ? "Tersalin" : "Salin laporan") {
                        UIPasteboard.general.string = report
                        copied = true
                    }
                    Button("Share") {
                        shareItems = [report]
                        showingShare = true
                    }
                }
                Text("Laporan hanya berisi fakta tercatat; tidak mengklaim support sudah mengubah apa pun. Kirim lewat kanal resmi Google Fi support sesudah kamu baca.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Laporan teknis (Inggris)") {
                Text(report).font(.caption).textSelection(.enabled)
            }
        }
        .navigationTitle("Support Ticket")
        .sheet(isPresented: $showingShare) { ShareSheet(items: shareItems) }
    }
}

struct EvidenceReportView: View {
    @EnvironmentObject private var store: InvestigationStore
    @State private var shareItems: [Any] = []
    @State private var showingShare = false

    var body: some View {
        List {
            Section {
                HStack {
                    Button("Export TXT") { share(kind: "txt") }
                    Button("Export JSON") { share(kind: "json") }
                    Button("Export CSV") { share(kind: "csv") }
                }
            }
            Section("Technical Evidence Report") {
                Text(store.exportTXT()).font(.caption).textSelection(.enabled)
            }
        }
        .navigationTitle("Evidence Report")
        .sheet(isPresented: $showingShare) { ShareSheet(items: shareItems) }
    }

    private func share(kind: String) {
        if let url = store.exportFile(kind: kind) {
            shareItems = [url]
            showingShare = true
        }
    }
}
