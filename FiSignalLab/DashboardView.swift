import SwiftUI
import UIKit

struct DashboardView: View {
    @StateObject private var service = DiagnosisService()
    @EnvironmentObject private var sessionLog: SessionLog
    @State private var showShare = false
    @State private var copied = false

    private var snap: DiagnosisSnapshot { service.snapshot }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HonestLimitBanner()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section("Jalur jaringan (NWPathMonitor)") {
                    row("Status path", snap.pathStatus)
                    row("Wi-Fi", snap.usesWiFi ? "ya" : "tidak")
                    row("Seluler", snap.usesCellular ? "ya" : "tidak")
                    row("Ethernet", snap.usesWiredEthernet ? "ya" : "tidak")
                    row("Expensive", snap.isExpensive ? "ya" : "tidak")
                    row("Constrained (Low Data Mode)", snap.isConstrained ? "ya" : "tidak")
                }

                Section("Carrier (CoreTelephony)") {
                    row("Nama carrier", display(snap.carrierName))
                    row("MCC", display(snap.mobileCountryCode))
                    row("MNC", display(snap.mobileNetworkCode))
                    row("Kode negara ISO", display(snap.isoCountryCode))
                    row("Radio access technology", display(snap.radioAccessTechnology))
                    row("Status data seluler app", snap.cellularDataState)
                    Text("Di iOS modern, API publik carrier sering mengembalikan nilai kosong. Itu batas Apple, bukan error app — dan tidak bisa diakali tanpa private API/jailbreak.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    NavigationLink {
                        WhySOSView()
                    } label: {
                        Label("Kenapa SOS? Apa yang bisa dan tidak bisa diubah",
                              systemImage: "questionmark.circle")
                    }
                }

                Section {
                    Button {
                        service.refresh()
                        sessionLog.add("Refresh diagnosis: path=\(service.snapshot.pathStatus), Wi-Fi=\(service.snapshot.usesWiFi), seluler=\(service.snapshot.usesCellular), carrier=\(display(service.snapshot.carrierName))")
                    } label: {
                        Label("Refresh diagnosis", systemImage: "arrow.clockwise")
                    }

                    Button {
                        UIPasteboard.general.string = snap.reportText
                        copied = true
                        sessionLog.add("Laporan diagnosis disalin ke clipboard")
                    } label: {
                        Label(copied ? "Tersalin ✓" : "Salin laporan diagnosis",
                              systemImage: "doc.on.doc")
                    }

                    Button {
                        showShare = true
                    } label: {
                        Label("Bagikan laporan", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .navigationTitle("Diagnosis")
            .sheet(isPresented: $showShare) {
                ShareSheet(items: [snap.reportText])
            }
        }
    }

    private func display(_ value: String?) -> String {
        guard let value, !value.isEmpty else { return "tidak tersedia dari API publik" }
        return value
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
