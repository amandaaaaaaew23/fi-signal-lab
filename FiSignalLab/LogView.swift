import SwiftUI
import UIKit

/// Log sesi. Di-push dari tab Laporan (tanpa NavigationStack sendiri).
struct LogView: View {
    @EnvironmentObject private var sessionLog: SessionLog
    @State private var showShare = false

    var body: some View {
        List {
            if sessionLog.entries.isEmpty {
                Text("Log masih kosong. Refresh diagnosis, tes operator, atau centang checklist untuk mulai mencatat.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(sessionLog.entries.enumerated()), id: \.offset) { _, entry in
                    Text(entry)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                }
            }

            Section {
                Button {
                    UIPasteboard.general.string = sessionLog.exportText
                } label: {
                    Label("Salin log", systemImage: "doc.on.doc")
                }
                Button {
                    showShare = true
                } label: {
                    Label("Ekspor log sebagai teks", systemImage: "square.and.arrow.up")
                }
                Button(role: .destructive) {
                    sessionLog.clear()
                } label: {
                    Label("Hapus log", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Log Sesi")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [sessionLog.exportText])
        }
    }
}
