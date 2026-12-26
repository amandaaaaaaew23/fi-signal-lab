import SwiftUI
import UIKit

/// Tab Laporan: ekspor laporan lengkap untuk support Google Fi
/// (Bahasa Inggris siap tempel + versi Bahasa Indonesia).
struct SupportReportView: View {
    @EnvironmentObject private var store: NetworkTestStore
    @EnvironmentObject private var sessionLog: SessionLog
    @StateObject private var diagnosisService = DiagnosisService()

    @AppStorage(SupportReport.carrierBundleDefaultsKey)
    private var carrierBundleVersion: String = ""

    @State private var language = 0 // 0 = English, 1 = Bahasa Indonesia
    @State private var showShare = false
    @State private var copied = false
    @State private var generatedAt = Date()

    private var reportText: String {
        if language == 0 {
            return SupportReport.english(diagnosis: diagnosisService.snapshot,
                                         tests: store.tests,
                                         carrierBundleVersion: carrierBundleVersion
                                            .trimmingCharacters(in: .whitespaces),
                                         generatedAt: generatedAt)
        } else {
            return SupportReport.indonesian(diagnosis: diagnosisService.snapshot,
                                            tests: store.tests,
                                            carrierBundleVersion: carrierBundleVersion
                                                .trimmingCharacters(in: .whitespaces),
                                            generatedAt: generatedAt)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Laporan ini menggabungkan diagnosis, riwayat tes operator (\(store.tests.count) entri), status checklist, dan info perangkat. Versi Inggris siap ditempel ke chat/email support Google Fi.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    TextField("Versi carrier bundle (mis. Carrier 62.0)",
                              text: $carrierBundleVersion)
                        .autocorrectionDisabled()
                    Text("Cara cek: Settings > General > About > baris Carrier. API publik iOS tidak bisa membaca versi carrier bundle, jadi catat manual di sini — tersimpan dan ikut masuk laporan.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        openAppSettings()
                    } label: {
                        Label("Buka Settings untuk cek", systemImage: "gearshape")
                    }
                } header: {
                    Text("Versi carrier bundle")
                }

                Section {
                    Picker("Bahasa laporan", selection: $language) {
                        Text("English (support)").tag(0)
                        Text("Bahasa Indonesia").tag(1)
                    }
                    .pickerStyle(.segmented)

                    Button {
                        diagnosisService.refresh()
                        generatedAt = Date()
                        copied = false
                        sessionLog.add("Laporan support diperbarui (diagnosis segar)")
                    } label: {
                        Label("Perbarui diagnosis + timestamp",
                              systemImage: "arrow.clockwise")
                    }
                }

                Section("Pratinjau laporan") {
                    Text(reportText)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                }

                Section {
                    Button {
                        UIPasteboard.general.string = reportText
                        copied = true
                        sessionLog.add("Laporan support disalin (\(language == 0 ? "EN" : "ID"))")
                    } label: {
                        Label(copied ? "Tersalin ✓" : "Salin laporan",
                              systemImage: "doc.on.doc")
                    }
                    Button {
                        showShare = true
                    } label: {
                        Label("Bagikan laporan", systemImage: "square.and.arrow.up")
                    }
                    NavigationLink {
                        LogView()
                    } label: {
                        Label("Log sesi", systemImage: "list.bullet.rectangle")
                    }
                }
            }
            .navigationTitle("Laporan Support")
            .sheet(isPresented: $showShare) {
                ShareSheet(items: [reportText])
            }
            .onAppear {
                generatedAt = Date()
            }
        }
    }
}

#Preview {
    SupportReportView()
        .environmentObject(NetworkTestStore())
        .environmentObject(SessionLog())
}
