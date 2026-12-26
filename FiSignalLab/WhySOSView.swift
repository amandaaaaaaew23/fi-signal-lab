import SwiftUI

/// Halaman penjelasan. Di-push dari tab Diagnosis (tanpa NavigationStack
/// sendiri). Isi apa adanya: registrasi roaming diputuskan server
/// operator, setting lokal tidak bisa membukanya, app ini tidak bisa
/// memaksa sinyal.
struct WhySOSView: View {
    var body: some View {
        List {
            Section {
                HonestLimitBanner()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Kenapa line Fi tampil SOS di Indonesia?") {
                paragraph("Kebijakan resmi Google Fi: layanan harus diaktifkan dan dipakai dulu di Amerika Serikat — minimal 1 hari — sebelum digunakan di luar negeri. Aturan ini berlaku untuk semua SIM, termasuk eSIM. Sumber: support.google.com/fi/answer/6157794")
                paragraph("SOS/No Service artinya iPhone melihat tower operator Indonesia, tetapi registrasi line Fi ditolak jaringan. Registrasi roaming adalah autentikasi SIM/eSIM ke jaringan operator mitra, dan keputusannya dibuat di server operator (HLR home network T-Mobile/Google Fi), bukan di iPhone. Kalau server menilai line belum memenuhi syarat aktivasi AS, registrasi ditolak — apa pun setting lokalnya.")
                paragraph("GPS, alamat IP, VPN, dan lokasi yang dilaporkan app TIDAK menentukan izin roaming. Carrier menilai dari autentikasi SIM dan riwayat aktivasi/pemakaian line di AS. Spoof lokasi dari app tidak mengubah apa pun, dan app non-jailbreak tidak punya akses ke baseband/IMS untuk memaksanya.")
                paragraph("Partner roaming T-Mobile terdaftar di Indonesia (per 31 Oktober 2026): Telkomsel, XL Axiata, Indosat Ooredoo. Tes Manual Network Selection yang berarti adalah di tiga operator itu — catat hasilnya di tab Tes Operator. Tri/Smartfren bukan partner terdaftar; ditolak di sana tidak membuktikan apa-apa.")
            }

            Section("Yang BISA diubah setting lokal") {
                bullet("APN (h2g2) — mengatur jalur data/MMS/hotspot SETELAH registrasi diterima. Berguna bila sinyal sudah terhubung tapi data/MMS mati.")
                bullet("Data Roaming ON, Network Selection manual, restart, Reset Network Settings — memastikan iPhone benar-benar mencoba registrasi ke operator yang tepat.")
                bullet("Carrier bundle resmi dari Apple/operator — berisi setting APN/IMS/fitur jaringan. Versinya bisa dicek di Settings > General > About > Carrier, dan layak dicatat untuk support (tab Laporan).")
                bullet("Profil konfigurasi (.mobileconfig) — hanya wadah resmi untuk APN dan setting sejenis di atas.")
            }

            Section("Yang TIDAK BISA diubah setting lokal") {
                bullet("Izin registrasi roaming. Itu keputusan server operator (HLR) berdasarkan status aktivasi line. Tidak ada setting di iPhone yang bisa membukanya.")
                bullet("Carrier bundle modifikasi (.ipcc) / CarrierSelector, Nugget, TrollStore, lpac/OpenEUICC, klien IMS buatan sendiri — riset komunitas/GitHub menunjukkan semuanya hanya mengubah setting lokal atau manajemen eSIM di perangkat. Tidak satu pun bisa membuka registrasi roaming line yang belum aktivasi+pakai di AS, karena penolakannya terjadi di server.")
                bullet("IMEI/SIM manipulation — di luar batas app ini dan tidak menyelesaikan izin server.")
            }

            Section("Peringatan anti-scam") {
                paragraph("Waspada klaim \"bypass aktivasi Google Fi via carrier bundle/profile/jasa aktivasi\" berbayar. Bundle dan profil hanya mengubah setting lokal; mereka tidak bisa mengubah keputusan HLR server operator. Kalau ada yang menjual itu sebagai pembuka sinyal, itu klaim palsu — uang hilang, line tetap SOS. Satu-satunya pihak yang bisa mengubah status line adalah Google Fi/T-Mobile di sisi server, atau pemenuhan syarat aktivasi di AS secara fisik.")
            }

            Section("Jalur realistis mendapat sinyal seluler") {
                Label("Aktivasi + pakai di AS lewat HP fisik/host — line diaktifkan dan dipakai minimal 1 hari di HP fisik yang benar-benar berada di AS (pergi sendiri, titip host/orang tepercaya di AS, atau rental HP fisik AS yang bisa pasang eSIM sendiri), baru setelah itu roaming di Indonesia punya peluang diterima.",
                      systemImage: "airplane")
                Label("Minta Google Fi memeriksa provisioning line — kirim laporan lengkap dari tab Laporan (tes 3 partner + checklist + versi carrier bundle). Support bisa memastikan status aktivasi tercatat atau tidak; mereka tidak bisa menembus syarat aktivasi yang memang belum terpenuhi, tapi bukti rapi mempercepat jawaban pasti.",
                      systemImage: "doc.text")
                Label("Line lain untuk sinyal lokal — eSIM/SIM Indonesia atau travel eSIM untuk data dan nomor lokal, sambil menunggu kesempatan aktivasi Fi di AS. Ini satu-satunya cara dapat sinyal seluler di Indonesia hari ini bila line Fi belum memenuhi syarat.",
                      systemImage: "arrow.triangle.swap")
                Label("Wi-Fi Calling bukan pengganti sinyal — hanya telepon/SMS lewat Wi-Fi. Berguna, tapi tidak memberi registrasi seluler dan tidak membuka roaming.",
                      systemImage: "wifi")
            }

            Section("Batas app ini, apa adanya") {
                paragraph("FiSignalLab hanya memakai API publik iOS, tanpa private API, tanpa jailbreak, tanpa manipulasi IMEI/SIM. App ini mencatat tes, mendiagnosis, membuat profil APN, dan menyusun laporan support. App ini TIDAK bisa memaksa sinyal, dan tidak ada app non-jailbreak yang bisa.")
            }
        }
        .navigationTitle("Kenapa SOS")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.body)
            .padding(.vertical, 2)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
            Text(text)
                .font(.body)
        }
        .padding(.vertical, 2)
    }
}
