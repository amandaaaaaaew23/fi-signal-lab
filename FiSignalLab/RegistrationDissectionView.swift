import SwiftUI
import UIKit

/// Tab "Bedah": Field Test Mode, arti reject cause, matriks eksperimen
/// berurutan, dan logger gabungan + ekspor laporan.
///
/// Ini sistem eksperimen untuk menemukan celah registrasi, bukan vonis.
/// Tiap tahap menghasilkan data; cabang keputusan menentukan tahap
/// berikutnya dari hasil nyata di line pengguna.
struct RegistrationDissectionView: View {
    @EnvironmentObject private var store: CombinedExperimentStore
    @EnvironmentObject private var sessionLog: SessionLog

    @State private var stage: ExperimentStage = .baselinePLMN
    @State private var operatorName: String = OperatorOption.indonesia[0].name
    @State private var bundleBefore = ""
    @State private var bundleAfter = ""
    @State private var apn = "h2g2"
    @State private var rejectCause = ""
    @State private var servingPLMN = ""
    @State private var rsrp = ""
    @State private var band = ""
    @State private var result: NetworkTestResult = .sosRemains
    @State private var note = ""
    @State private var showingShare = false
    @State private var copied = false

    var body: some View {
        NavigationStack {
            List {
                fieldTestSection
                rejectCauseSection
                matrixSection
                loggerSection
                historySection
            }
            .navigationTitle("Bedah Registrasi")
            .sheet(isPresented: $showingShare) {
                ShareSheet(items: [store.exportReport()])
            }
        }
    }

    // MARK: - Field Test Mode

    private var fieldTestSection: some View {
        Section {
            step(1, "Buka Phone > Keypad, ketik *3001#12345#* lalu tekan tombol panggil. Field Test Mode bawaan iOS akan terbuka (tanpa jailbreak).")
            step(2, "Cari menu serving cell / LTE (nama menu beda antar versi iOS): catat Serving PLMN (MCC-MNC operator yang sedang dicoba iPhone), RSRP dalam dBm (makin dekat ke 0 makin kuat, mis. -85 kuat, -120 lemah), dan band yang dipakai.")
            step(3, "Bila ada kolom reject/cause/EMM cause, catat kodenya persis (mis. 11, 13, 15, 17). Ini jawaban jaringan kenapa registrasi ditolak — data paling berharga di seluruh eksperimen.")
            step(4, "Ulangi pembacaan saat memilih operator manual (Settings > Cellular > line Fi > Network Selection) untuk Telkomsel, XL, Indosat. Tiap pembacaan simpan sebagai entri logger gabungan di bawah.")
            step(5, "Keluar dari Field Test dengan tombol Home/gesture seperti app biasa. Menu ini hanya membaca, tidak mengubah setting.")
            Button {
                if let url = URL(string: "tel://*3001%2312345%23*") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("Buka dial pad Field Test", systemImage: "phone.connection.fill")
            }
        } header: {
            Text("Field Test Mode iOS")
        } footer: {
            Text("Di iOS modern sebagian kolom Field Test bisa kosong/terbatas. Kolom kosong tetap dicatat apa adanya — jangan diisi tebakan.")
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.footnote.bold())
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.accentColor.opacity(0.15)))
            Text(text)
                .font(.footnote)
        }
    }

    // MARK: - Reject cause

    private var rejectCauseSection: some View {
        Section {
            ForEach(RejectCauseInfo.relevant) { info in
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(info.code) — \(info.name)")
                        .font(.subheadline.bold())
                    Text(info.meaningID)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text("Arti reject cause LTE")
        }
    }

    // MARK: - Matriks eksperimen

    private var matrixSection: some View {
        Section {
            ForEach(ExperimentStage.allCases) { stage in
                DisclosureGroup {
                    matrixRow("Hipotesis", stage.hypothesis)
                    matrixRow("Langkah", stage.steps)
                    matrixRow("Data dicatat", stage.dataRecorded)
                    matrixRow("Cabang keputusan", stage.decisionBranch)
                } label: {
                    Text(stage.title)
                        .font(.subheadline.bold())
                }
            }
        } header: {
            Text("Matriks eksperimen berurutan")
        } footer: {
            Text("Jalankan berurutan. Hasil tiap tahap menentukan cabang berikutnya — jangan lompat ke swap bundle sebelum baseline + Field Test tercatat.")
        }
    }

    private func matrixRow(_ label: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Text(text)
                .font(.footnote)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Logger gabungan

    private var loggerSection: some View {
        Section {
            Picker("Tahap", selection: $stage) {
                ForEach(ExperimentStage.allCases) { stage in
                    Text(stage.title).tag(stage)
                }
            }
            Picker("Operator", selection: $operatorName) {
                ForEach(OperatorOption.indonesia) { op in
                    Text(op.name).tag(op.name)
                }
            }
            TextField("Bundle sebelum", text: $bundleBefore)
                .autocorrectionDisabled()
            TextField("Bundle sesudah", text: $bundleAfter)
                .autocorrectionDisabled()
            TextField("APN", text: $apn)
                .autocorrectionDisabled()
            TextField("Reject cause (mis. #13, kosong bila tidak tampil)", text: $rejectCause)
                .autocorrectionDisabled()
            TextField("Serving PLMN (mis. 510-10)", text: $servingPLMN)
                .autocorrectionDisabled()
            TextField("RSRP (mis. -102 dBm)", text: $rsrp)
                .autocorrectionDisabled()
            TextField("Band (mis. B3 / n28)", text: $band)
                .autocorrectionDisabled()
            Picker("Hasil akhir", selection: $result) {
                ForEach(NetworkTestResult.allCases) { result in
                    Text(result.labelID).tag(result)
                }
            }
            TextField("Catatan", text: $note)
            Button {
                let entry = CombinedExperimentEntry(
                    timestamp: Date(),
                    stage: stage,
                    operatorName: operatorName,
                    bundleBefore: bundleBefore.trimmingCharacters(in: .whitespacesAndNewlines),
                    bundleAfter: bundleAfter.trimmingCharacters(in: .whitespacesAndNewlines),
                    apn: apn.trimmingCharacters(in: .whitespacesAndNewlines),
                    rejectCause: rejectCause.trimmingCharacters(in: .whitespacesAndNewlines),
                    servingPLMN: servingPLMN.trimmingCharacters(in: .whitespacesAndNewlines),
                    rsrp: rsrp.trimmingCharacters(in: .whitespacesAndNewlines),
                    band: band.trimmingCharacters(in: .whitespacesAndNewlines),
                    result: result,
                    note: note.trimmingCharacters(in: .whitespacesAndNewlines)
                )
                store.add(entry)
                sessionLog.add("Bedah \(stage.title) \(operatorName): \(result.labelID) reject=\(entry.rejectCause.isEmpty ? "-" : entry.rejectCause)")
                note = ""
            } label: {
                Label("Simpan entri gabungan", systemImage: "plus.circle.fill")
            }
            HStack {
                Button {
                    UIPasteboard.general.string = store.exportReport()
                    copied = true
                } label: {
                    Label(copied ? "Tersalin" : "Salin laporan gabungan",
                          systemImage: "doc.on.doc")
                }
                Spacer()
                Button {
                    showingShare = true
                } label: {
                    Label("Ekspor", systemImage: "square.and.arrow.up")
                }
            }
            .font(.footnote)
            .disabled(store.entries.isEmpty)
        } header: {
            Text("Logger gabungan")
        }
    }

    // MARK: - Riwayat

    private var historySection: some View {
        Section {
            if store.entries.isEmpty {
                Text("Belum ada entri. Mulai dari tahap 1 baseline.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(store.entries) { entry in
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(entry.stage.title) — \(entry.operatorName): \(entry.result.labelID)")
                        .font(.subheadline.bold())
                    Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Bundle \(entry.bundleBefore) → \(entry.bundleAfter) | APN \(entry.apn) | Reject \(entry.rejectCause.isEmpty ? "-" : entry.rejectCause) | PLMN \(entry.servingPLMN.isEmpty ? "-" : entry.servingPLMN) | RSRP \(entry.rsrp.isEmpty ? "-" : entry.rsrp) | Band \(entry.band.isEmpty ? "-" : entry.band)")
                        .font(.footnote)
                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in
                for index in offsets {
                    store.delete(store.entries[index])
                }
            }
        } header: {
            Text("Riwayat bedah (\(store.entries.count))")
        }
    }
}

#Preview {
    RegistrationDissectionView()
        .environmentObject(CombinedExperimentStore())
        .environmentObject(SessionLog())
}
