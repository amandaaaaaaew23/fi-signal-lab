import SwiftUI
import UIKit

struct APNProfileView: View {
    @EnvironmentObject private var sessionLog: SessionLog
    @State private var shareURL: URL?
    @State private var showShare = false
    @State private var errorMessage: String?
    @State private var copiedValue: String?

    // Editor APN manual
    @State private var manualAPN = ""
    @State private var manualUsername = ""
    @State private var manualPassword = ""
    @State private var manualProxy = ""
    @State private var manualPort = ""
    @State private var manualAuth = "CHAP"
    @State private var showManualPreview = false

    private var manualConfig: APNConfig {
        APNConfig(apn: manualAPN,
                  username: manualUsername,
                  password: manualPassword,
                  proxy: manualProxy,
                  port: manualPort,
                  authType: manualAuth)
    }

    /// Nilai resmi Google Fi untuk iPhone (Google Fi Help).
    /// Sebagian tidak punya field di payload .mobileconfig publik,
    /// jadi hanya bisa diisi manual di Settings > Cellular >
    /// Cellular Data Network bila menu itu muncul.
    private struct OfficialValue: Identifiable {
        let label: String
        let value: String
        var id: String { label }
    }

    private let officialValues: [OfficialValue] = [
        OfficialValue(label: "Cellular Data APN", value: "h2g2"),
        OfficialValue(label: "LTE Setup APN", value: "h2g2"),
        OfficialValue(label: "MMS APN", value: "h2g2"),
        OfficialValue(label: "MMSC", value: "http://m.fi.goog/mms/wapenc"),
        OfficialValue(label: "MMS Max Message Size", value: "23456789"),
        OfficialValue(label: "Personal Hotspot APN", value: "h2g2-t"),
        OfficialValue(label: "MCC / MNC", value: "310 / 260 (varian 310-240)")
    ]

    var body: some View {
        NavigationStack {
            List {
                warningSection
                presetSection
                officialValuesSection
                manualEditorSection
                if showManualPreview && manualConfig.isValid {
                    manualPreviewSection
                }
            }
            .navigationTitle("Profil APN")
            .sheet(isPresented: $showShare) {
                if let shareURL {
                    ShareSheet(items: [shareURL])
                }
            }
            .alert("Gagal membuat profil",
                   isPresented: Binding(get: { errorMessage != nil },
                                        set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var warningSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Label("Baca dulu sebelum install", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                Text("Profil APN hanya mengatur jalur data SETELAH registrasi jaringan diterima. Profil apa pun TIDAK memperbaiki No Service/SOS dan TIDAK membuka registrasi roaming — registrasi diputuskan server operator (HLR), bukan setting lokal.")
                    .font(.footnote)
                Text("Hanya satu payload cellular yang bisa terinstall dalam satu waktu; install profil baru menggantikan yang lama. Cara menghapus: Settings > General > VPN & Device Management > pilih profil FiSignalLab > Remove Profile.")
                    .font(.footnote)
            }
            .padding(.vertical, 4)
        }
    }

    private var presetSection: some View {
        Section {
            ForEach(APNPreset.all) { preset in
                VStack(alignment: .leading, spacing: 6) {
                    Text(preset.title)
                        .font(.headline)
                    Text(preset.sourceNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        share(config: preset.config,
                              displayName: preset.title,
                              identifierSuffix: preset.identifierSuffix,
                              fileName: preset.fileName,
                              logMessage: "Profil APN preset dibuat untuk di-share: \(preset.id)")
                    } label: {
                        Label("Share / export \(preset.fileName)",
                              systemImage: "square.and.arrow.up")
                            .font(.subheadline)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("Preset profil .mobileconfig")
        } footer: {
            Text("Simpan file-nya, lalu buka dari Files untuk install. iOS meminta konfirmasi di Settings > General > VPN & Device Management.")
        }
    }

    private var officialValuesSection: some View {
        Section {
            ForEach(officialValues) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.label)
                            .font(.subheadline)
                        Text(item.value)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    Spacer()
                    Button {
                        UIPasteboard.general.string = item.value
                        copiedValue = item.label
                    } label: {
                        Image(systemName: copiedValue == item.label
                              ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                }
            }
        } header: {
            Text("Nilai resmi Google Fi — isi manual di Settings")
        } footer: {
            Text("Sumber: Google Fi Help (halaman setup MMS iPhone). Payload .mobileconfig publik tidak punya field MMSC, APN hotspot terpisah, atau MCC/MNC, jadi nilai itu tidak bisa dimasukkan ke profil — hanya bisa diketik manual di Settings > Cellular > Cellular Data Network bila menu itu muncul. Google menyatakan pengisian manual terutama untuk iOS 16.3 ke bawah; di iOS lebih baru nilai ini biasanya sudah otomatis dari carrier bundle.")
        }
    }

    private var manualEditorSection: some View {
        Section {
            TextField("APN (wajib, mis. h2g2)", text: $manualAPN)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            TextField("Username (opsional)", text: $manualUsername)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            SecureField("Password (opsional)", text: $manualPassword)
            TextField("Proxy (opsional, host/IP saja)", text: $manualProxy)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
            TextField("Port (opsional, 1–65535)", text: $manualPort)
                .keyboardType(.numberPad)
            Picker("Autentikasi", selection: $manualAuth) {
                Text("CHAP").tag("CHAP")
                Text("PAP").tag("PAP")
            }

            let errors = manualConfig.validationErrors()
            if !manualAPN.isEmpty || !errors.isEmpty && manualAPN.isEmpty && (!manualProxy.isEmpty || !manualPort.isEmpty) {
                ForEach(errors, id: \.self) { error in
                    Label(error, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            if manualConfig.isValid {
                Label("Input valid — plist akan divalidasi ulang (parse-back) sebelum di-share.",
                      systemImage: "checkmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.green)
            }

            Button {
                showManualPreview.toggle()
            } label: {
                Label(showManualPreview ? "Sembunyikan pratinjau" : "Pratinjau .mobileconfig",
                      systemImage: "eye")
            }
            .disabled(!manualConfig.isValid)

            Button {
                share(config: manualConfig,
                      displayName: "APN manual (\(manualConfig.apn))",
                      identifierSuffix: "manual",
                      fileName: "FiSignalLab-APN-manual.mobileconfig",
                      logMessage: "Profil APN manual dibuat untuk di-share: \(manualConfig.apn)")
            } label: {
                Label("Share / export profil manual",
                      systemImage: "square.and.arrow.up")
            }
            .disabled(!manualConfig.isValid)
        } header: {
            Text("Editor APN manual")
        } footer: {
            Text("Profil dibuat murni dari input kamu di atas. Password yang kamu ketik ikut tertulis apa adanya di file .mobileconfig — jangan share file berisi password ke orang lain.")
        }
    }

    private var manualPreviewSection: some View {
        Section("Pratinjau .mobileconfig (manual)") {
            ScrollView(.horizontal) {
                Text(APNProfile.previewText(config: manualConfig,
                                            displayName: "APN manual (\(manualConfig.apn))",
                                            identifierSuffix: "manual"))
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
            }
            .frame(maxHeight: 320)
        }
    }

    private func share(config: APNConfig,
                       displayName: String,
                       identifierSuffix: String,
                       fileName: String,
                       logMessage: String) {
        do {
            shareURL = try APNProfile.writeTemporaryProfile(
                config: config,
                displayName: displayName,
                identifierSuffix: identifierSuffix,
                fileName: fileName)
            showShare = true
            sessionLog.add(logMessage)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
