import SwiftUI
import UIKit

/// Wrapper UIActivityViewController untuk share teks/file.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Banner batas jujur yang tampil di app.
struct HonestLimitBanner: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Batas jujur app ini", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
            Text("Aplikasi iOS non-jailbreak TIDAK bisa memaksa registrasi tower, mengubah baseband/IMS, spoof lokasi ke carrier, atau melewati syarat aktivasi Google Fi di AS. FiSignalLab adalah alat diagnosis + panduan + profil APN — bukan pemalsu sinyal.")
                .font(.footnote)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

func openAppSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
    }
}
