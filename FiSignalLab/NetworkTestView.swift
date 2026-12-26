import SwiftUI

/// Logger tes Manual Network Selection.
/// Alur: pilih operator → Mulai tes (timer jalan) → pindah ke Settings,
/// pilih operator manual, tunggu → balik ke app → pilih hasil → simpan.
/// App hanya mencatat observasi pengguna; registrasi diputuskan jaringan.
struct NetworkTestView: View {
    @EnvironmentObject private var store: NetworkTestStore
    @EnvironmentObject private var sessionLog: SessionLog

    @State private var selectedOperator: String = OperatorOption.indonesia[0].name
    @State private var useCustomOperator = false
    @State private var customOperatorName = ""
    @State private var selectedResult: NetworkTestResult = .sosRemains

    private var chosenOperatorName: String {
        useCustomOperator
            ? customOperatorName.trimmingCharacters(in: .whitespacesAndNewlines)
            : selectedOperator
    }

    private var chosenIsPartner: Bool {
        guard !useCustomOperator else { return false }
        return OperatorOption.indonesia.first { $0.name == selectedOperator }?.isListedPartner ?? false
    }

    var body: some View {
        NavigationStack {
            List {
                if let draft = store.draft {
                    runningSection(draft)
                } else {
                    startSection
                }
                historySection
            }
            .navigationTitle("Tes Operator")
        }
    }

    // MARK: - Mulai tes

    private var startSection: some View {
        Section {
            Text("Catat hasil memilih operator manual di Settings. Tiga operator pertama adalah partner roaming T-Mobile terdaftar di Indonesia (per 31 Oktober 2026) — tes di sanalah yang berarti untuk support Google Fi. Tri/Smartfren bukan partner terdaftar.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Picker("Operator", selection: $selectedOperator) {
                ForEach(OperatorOption.indonesia) { op in
                    Text(op.isListedPartner ? op.name : "\(op.name) (bukan partner)")
                        .tag(op.name)
                }
            }
            .disabled(useCustomOperator)

            Toggle("Operator lain (entri bebas)", isOn: $useCustomOperator)

            if useCustomOperator {
                TextField("Nama operator", text: $customOperatorName)
                    .autocorrectionDisabled()
            }

            Button {
                store.startDraft(operatorName: chosenOperatorName,
                                 isListedPartner: chosenIsPartner)
                sessionLog.add("Tes network selection dimulai: \(chosenOperatorName)")
            } label: {
                Label("Mulai tes", systemImage: "play.circle.fill")
            }
            .disabled(chosenOperatorName.isEmpty)
        } header: {
            Text("Tes baru")
        } footer: {
            Text("Setelah menekan Mulai tes, buka Settings > Cellular > line Google Fi > Network Selection, matikan Automatic, pilih operator yang sama, lalu tunggu di layar itu. Timer tetap jalan walau app di background.")
        }
    }

    // MARK: - Tes berjalan

    private func runningSection(_ draft: NetworkTestDraft) -> some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.operatorName)
                        .font(.headline)
                    Text(draft.isListedPartner
                         ? "Partner roaming terdaftar"
                         : "Bukan partner terdaftar")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Mulai \(timeText(draft.startedAt))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                TimelineView(.periodic(from: draft.startedAt, by: 1)) { context in
                    Text(NetworkSelectionTest.mmss(
                        Int(context.date.timeIntervalSince(draft.startedAt))))
                        .font(.system(.title, design: .monospaced))
                        .fontWeight(.semibold)
                }
            }

            Text("Di Settings: Cellular > line Google Fi > Network Selection > Automatic OFF > pilih \(draft.operatorName). Tunggu minimal 1–2 menit, perhatikan indikator sinyal, lalu catat hasilnya di sini.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button {
                openAppSettings()
            } label: {
                Label("Buka Settings", systemImage: "gearshape")
            }

            Picker("Hasil", selection: $selectedResult) {
                ForEach(NetworkTestResult.allCases) { result in
                    Text(result.labelID).tag(result)
                }
            }

            TextField("Catatan bebas (opsional)", text: Binding(
                get: { store.draft?.note ?? "" },
                set: { store.updateDraftNote($0) }
            ), axis: .vertical)
            .lineLimit(1...4)

            Button {
                if let entry = store.finishDraft(result: selectedResult) {
                    sessionLog.add("Tes network selection selesai: \(entry.operatorName), \(entry.durationText), hasil \(entry.result.labelID)")
                }
            } label: {
                Label("Simpan hasil tes", systemImage: "checkmark.circle.fill")
            }

            Button(role: .destructive) {
                sessionLog.add("Tes network selection dibatalkan: \(draft.operatorName)")
                store.cancelDraft()
            } label: {
                Label("Batalkan tes", systemImage: "xmark.circle")
            }
        } header: {
            Text("Tes berjalan")
        }
    }

    // MARK: - Riwayat

    private var historySection: some View {
        Section {
            if store.tests.isEmpty {
                Text("Belum ada riwayat tes. Hasil tes yang disimpan muncul di sini dan ikut masuk laporan support di tab Laporan.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.tests) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(entry.operatorName)
                                .font(.headline)
                            if entry.isListedPartner {
                                Text("partner")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.green.opacity(0.18))
                                    .clipShape(Capsule())
                            }
                            Spacer()
                            Text(entry.result.labelID)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(resultColor(entry.result))
                        }
                        Text("\(dateTimeText(entry.startedAt)) · durasi \(entry.durationText)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if !entry.note.isEmpty {
                            Text(entry.note)
                                .font(.footnote)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .onDelete { offsets in
                    let names = offsets.map { store.tests[$0].operatorName }
                    store.delete(atOffsets: offsets)
                    sessionLog.add("Riwayat tes dihapus: \(names.joined(separator: ", "))")
                }
            }
        } header: {
            Text("Riwayat tes (\(store.tests.count))")
        } footer: {
            if !store.tests.isEmpty {
                Text("Geser entri ke kiri untuk menghapus per entri.")
            }
        }
    }

    private func resultColor(_ result: NetworkTestResult) -> Color {
        switch result {
        case .connected: return .green
        case .rejected, .noService: return .red
        case .sosRemains, .notListed: return .orange
        }
    }

    private func timeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }

    private func dateTimeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.string(from: date)
    }
}

#Preview {
    NetworkTestView()
        .environmentObject(NetworkTestStore())
        .environmentObject(SessionLog())
}
