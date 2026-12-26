import SwiftUI

/// Tab "Eksperimen Bundle": panduan + pencatat tes swap carrier bundle
/// memakai tool desktop CarrierSelector lewat USB.
///
/// Urutan tes yang benar:
/// 1. Baseline manual PLMN (tab Tes Operator) SEBELUM swap.
/// 2. Pre-flight di tab ini sampai lengkap.
/// 3. Swap bundle di komputer, verifikasi carrier berubah di About.
/// 4. Tes ulang registrasi manual Telkomsel/XL/Indosat, catat di sini.
/// 5. Revert (Reset bindings / RESET) bila gagal atau APN/IMS rusak.
struct BundleExperimentView: View {
    @EnvironmentObject private var store: BundleExperimentStore
    @EnvironmentObject private var sessionLog: SessionLog

    @State private var bundleAfter = ""
    @State private var selectedOperator: String = OperatorOption.indonesia[0].name
    @State private var selectedResult: NetworkTestResult = .sosRemains
    @State private var testNote = ""
    @State private var revertNote = ""

    var body: some View {
        NavigationStack {
            List {
                hypothesisSection
                preflightSection
                guideSection
                experimentSection
                operatorTestSection
                revertSection
                historySection
            }
            .navigationTitle("Eksperimen Bundle")
        }
    }

    // MARK: - Hipotesis + peringatan

    private var hypothesisSection: some View {
        Section {
            Text("Hipotesis: flag lokal carrier bundle ikut menghalangi registrasi, jadi swap ke bundle Apple-signed lain yang kompatibel mengubah hasil tes operator. Belum terbukti untuk Google Fi — makanya dites dan diukur, bukan dijanjikan.")
                .font(.footnote)
            Text("Peringatan: bundle tidak berisi izin roaming sisi server (HLR). Swap bisa mengubah data, telepon, SMS, VoLTE, VoWiFi, dan 5G; APN/IMS bisa rusak. Jalan pulihnya ada di bagian Revert. Tool-nya eksperimental menurut proyeknya sendiri; semua operasi risiko sendiri dan butuh konfirmasi eksplisit di tool.")
                .font(.footnote)
                .foregroundStyle(.orange)
            Link("Sumber resmi: github.com/carrierselector/CarrierSelector",
                 destination: URL(string: "https://github.com/carrierselector/CarrierSelector")!)
                .font(.footnote)
        } header: {
            Text("Hipotesis eksperimen")
        }
    }

    // MARK: - Pre-flight

    private var preflightSection: some View {
        Section {
            TextField("Versi iOS (mis. 27.3)", text: $store.iosVersion)
                .autocorrectionDisabled()
            TextField("Carrier bundle saat ini (Settings > General > About > Carrier)",
                      text: $store.carrierBundleBefore)
                .autocorrectionDisabled()
            TextField("APN saat ini", text: $store.apnBefore)
                .autocorrectionDisabled()
            TextField("Status line sebelum eksperimen", text: $store.lineStatusBefore)
                .autocorrectionDisabled()
            Toggle("Baseline manual PLMN selesai (tab Tes Operator)", isOn: $store.baselineDone)
            Toggle("Backup iPhone selesai", isOn: $store.backupDone)
            Toggle("Komputer + kabel USB siap", isOn: $store.usbReady)
            Toggle("Baterai cukup (>50%)", isOn: $store.batteryOK)
            Label(store.preflightComplete
                    ? "Pre-flight lengkap. Lanjut ke panduan swap."
                    : "Pre-flight belum lengkap — jangan swap dulu.",
                  systemImage: store.preflightComplete ? "checkmark.circle.fill" : "exclamationmark.circle")
                .font(.footnote)
                .foregroundStyle(store.preflightComplete ? .green : .orange)
        } header: {
            Text("Pre-flight (tersimpan)")
        } footer: {
            Text("CarrierSelector 7.1.1 butuh iOS 18.0+ dan komputer macOS 12+/Windows/Linux. Di Windows perlu Apple Mobile Device Service; di Linux perlu usbmuxd + libusb.")
        }
    }

    // MARK: - Panduan swap

    private var guideSection: some View {
        Section {
            step(1, "Unduh CarrierSelector 7.1.1 dari halaman Releases resmi repo di atas, sesuai OS komputer. Verifikasi SHA-256 dengan SHA256SUMS.txt sebelum menjalankan.")
            step(2, "macOS: app ad-hoc signed tanpa notarisasi — klik kanan > Open, atau System Settings > Privacy & Security > Open Anyway. Jangan matikan Gatekeeper/SIP global. Windows: jaga folder engine/ di samping .exe. Linux: jaga engine/ di samping binary.")
            step(3, "Hubungkan iPhone via USB, unlock, tap Trust bila diminta. Tool tidak pairing otomatis (autopair mati) — pairing adalah tindakanmu.")
            step(4, "Di tool, baca dulu profil aktif tiap line (inspect/refresh) dan cocokkan dengan catatan pre-flight. Pilih line Google Fi saja — bundle dipilih per line, line lain jangan disentuh.")
            step(5, "Pilih bundle target dari katalog yang kompatibel model/board/build iOS-mu. Target eksperimen pertama: bundle keluarga T-Mobile AS versi sama dengan bundle saat ini (mis. varian Wholesale/retail bila katalog menawarkannya untuk line Fi/MVNO), karena Fi berjalan di jaringan T-Mobile MCC 310 MNC 260. Expert mode mati secara default; nyalakan hanya bila varian target tidak tampil, dan baca peringatannya.")
            step(6, "Apply dan konfirmasi dialog penulisan. Tool memverifikasi tanda tangan Apple P-384 + kompatibilitas sebelum menulis. iPhone akan reboot; tool memantau profil sesudah reboot (timeout verifikasi 90 detik) dan melaporkan rollback/penolakan bila profil yang tampil beda.")
            step(7, "Sesudah reboot, verifikasi Settings > General > About > Carrier berubah ke bundle target. Catat nama + versi persisnya di bagian Eksperimen di bawah, lalu mulai entri eksperimen.")
            step(8, "Cek APN line Fi tetap h2g2 (Settings > Cellular > line Fi > Cellular Data Network). Bila APN berubah/kosong, isi manual h2g2 sebelum tes operator.")
        } header: {
            Text("Panduan swap (di komputer)")
        } footer: {
            Text("Langkah di atas diringkas dari README + release notes resmi CarrierSelector 7.1.1. Bila tampilan tool beda, ikuti tool-nya dan catat bedanya di catatan tes.")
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

    // MARK: - Entri eksperimen

    private var experimentSection: some View {
        Section {
            TextField("Bundle sesudah swap (nama + versi dari About)", text: $bundleAfter)
                .autocorrectionDisabled()
            Button {
                store.startExperiment(bundleAfter: bundleAfter)
                sessionLog.add("Eksperimen bundle dimulai: \(store.carrierBundleBefore) -> \(bundleAfter)")
                bundleAfter = ""
            } label: {
                Label("Mulai entri eksperimen", systemImage: "flask.fill")
            }
            .disabled(bundleAfter.trimmingCharacters(in: .whitespaces).isEmpty
                      || !store.preflightComplete)
            if let latest = store.experiments.first {
                Text("Terbaru: \(latest.bundleBefore) → \(latest.bundleAfter), \(latest.operatorResults.count) hasil operator\(latest.revertedAt == nil ? "" : ", sudah revert").")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Entri eksperimen")
        }
    }

    // MARK: - Tes operator sesudah swap

    private var operatorTestSection: some View {
        Section {
            if let draft = store.draft {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = max(0, Int(context.date.timeIntervalSince(draft.startedAt)))
                    Label("Tes \(draft.operatorName) berjalan: \(NetworkSelectionTest.mmss(elapsed))",
                          systemImage: "timer")
                        .font(.headline)
                }
                Picker("Hasil", selection: $selectedResult) {
                    ForEach(NetworkTestResult.allCases) { result in
                        Text(result.labelID).tag(result)
                    }
                }
                TextField("Catatan (mis. muncul Telkomsel, dipilih, tetap SOS)", text: $testNote)
                Button {
                    if let entry = store.finishOperatorTest(result: selectedResult, note: testNote) {
                        sessionLog.add("Tes bundle \(entry.operatorName): \(entry.result.labelID) (\(NetworkSelectionTest.mmss(entry.durationSeconds)))")
                    }
                    testNote = ""
                } label: {
                    Label("Simpan hasil tes", systemImage: "checkmark.circle.fill")
                }
                Button(role: .destructive) {
                    store.cancelOperatorTest()
                } label: {
                    Label("Batalkan tes", systemImage: "xmark.circle")
                }
            } else {
                Picker("Operator", selection: $selectedOperator) {
                    ForEach(OperatorOption.indonesia) { op in
                        Text(op.isListedPartner ? op.name : "\(op.name) (bukan partner)")
                            .tag(op.name)
                    }
                }
                Button {
                    store.startOperatorTest(operatorName: selectedOperator)
                    sessionLog.add("Tes bundle dimulai: \(selectedOperator)")
                } label: {
                    Label("Mulai tes operator", systemImage: "play.circle.fill")
                }
                .disabled(store.experiments.isEmpty)
            }
        } header: {
            Text("Tes registrasi sesudah swap")
        } footer: {
            Text("Ulangi untuk Telkomsel, XL Axiata, Indosat Ooredoo: Settings > Cellular > line Fi > Network Selection > matikan Automatic > pilih operator > tunggu 2–3 menit > simpan hasil di sini. Sesudah selesai kembalikan Automatic ON.")
        }
    }

    // MARK: - Revert

    private var revertSection: some View {
        Section {
            step(1, "Hubungkan iPhone via USB, buka CarrierSelector, pilih line Google Fi, jalankan Reset bindings (RESET) dan konfirmasi. Ini menghapus binding bundle hasil swap dan mengembalikan profil bawaan iOS; iPhone reboot dan tool memverifikasi sesudahnya.")
            step(2, "Verifikasi Settings > General > About > Carrier kembali ke bundle sebelum eksperimen.")
            step(3, "Verifikasi APN line Fi kembali h2g2; isi manual bila kosong/berubah.")
            step(4, "Cek status line (SOS/No Service/sinyal) dan catat. Bila profil lama dari tool lain (mis. CarrierSIM) yang terpasang, RESET CarrierSelector mungkin tidak menghapusnya — itu dinyatakan panduan komunitas, bukan README resmi; jalan terakhirnya Reset Network Settings atau erase, pikir dulu sebelum melakukannya.")
            Toggle("Reset bindings / RESET selesai", isOn: $store.revertResetDone)
            Toggle("Carrier di About kembali seperti semula", isOn: $store.revertBundleVerified)
            Toggle("APN terverifikasi h2g2", isOn: $store.revertAPNVerified)
            Toggle("Status line sesudah revert dicek", isOn: $store.revertLineChecked)
            TextField("Catatan revert", text: $revertNote)
            Button {
                store.markReverted(note: revertNote)
                sessionLog.add("Eksperimen bundle di-revert. \(revertNote)")
                revertNote = ""
            } label: {
                Label("Tandai eksperimen sudah revert", systemImage: "arrow.uturn.backward.circle.fill")
            }
            .disabled(store.experiments.isEmpty)
        } header: {
            Text("Revert ke bundle asli")
        }
    }

    // MARK: - Riwayat

    private var historySection: some View {
        Section {
            if store.experiments.isEmpty {
                Text("Belum ada eksperimen tercatat.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(store.experiments) { experiment in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(experiment.bundleBefore) → \(experiment.bundleAfter)")
                        .font(.subheadline.bold())
                    Text(experiment.startedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(experiment.operatorResults) { result in
                        Text("• \(result.operatorName): \(result.result.labelID) (\(NetworkSelectionTest.mmss(result.durationSeconds)))\(result.note.isEmpty ? "" : " — \(result.note)")")
                            .font(.footnote)
                    }
                    if let revertedAt = experiment.revertedAt {
                        Text("Revert: \(revertedAt.formatted(date: .abbreviated, time: .shortened))\(experiment.revertNote.isEmpty ? "" : " — \(experiment.revertNote)")")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in
                for index in offsets {
                    store.delete(store.experiments[index])
                }
            }
        } header: {
            Text("Riwayat eksperimen")
        }
    }
}

#Preview {
    BundleExperimentView()
        .environmentObject(BundleExperimentStore())
        .environmentObject(SessionLog())
}
