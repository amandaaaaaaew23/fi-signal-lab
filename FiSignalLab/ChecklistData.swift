import Foundation

struct ChecklistStep: Identifiable {
    let id: String
    let title: String
    let titleEN: String
    let detail: String
    var warning: String? = nil
}

/// Definisi checklist + status centang, dipakai bersama oleh tab Checklist
/// dan generator laporan support. Key UserDefaults sama dengan v1 agar
/// centang lama tidak hilang saat upgrade.
enum ChecklistData {
    static let defaultsKey = "fisignallab.checklist"

    static let steps: [ChecklistStep] = [
        ChecklistStep(
            id: "data-roaming",
            title: "Data Roaming ON",
            titleEN: "Data Roaming turned ON for the Google Fi line",
            detail: "Settings > Cellular > line Google Fi > Data Roaming > ON. Tanpa ini, line Fi tidak akan mencoba data di jaringan operator Indonesia."
        ),
        ChecklistStep(
            id: "network-selection",
            title: "Network Selection manual (3 partner)",
            titleEN: "Manual network selection tried on Telkomsel, XL Axiata, and Indosat Ooredoo",
            detail: "Settings > Cellular > line Google Fi > Network Selection > matikan Automatic, lalu coba tiga partner roaming terdaftar satu per satu: Telkomsel, XL Axiata, Indosat Ooredoo. Catat tiap percobaan di tab Tes Operator (timer + hasil). Kalau ketiganya ditolak/SOS, itu tanda registrasi memang belum diizinkan server operator — bukan salah setting."
        ),
        ChecklistStep(
            id: "apn-h2g2",
            title: "APN h2g2",
            titleEN: "APN set to h2g2",
            detail: "APN data Google Fi adalah h2g2. Kalau menu Cellular Data Network tidak muncul, pakai tab APN di app ini untuk membuat profil .mobileconfig. Ingat: APN hanya mengatur data setelah registrasi diterima, tidak memperbaiki No Service."
        ),
        ChecklistStep(
            id: "carrier-bundle-version",
            title: "Catat versi carrier bundle",
            titleEN: "Carrier bundle version recorded from Settings > General > About",
            detail: "Settings > General > About > lihat baris Carrier (mis. \"Carrier 62.0\" atau nama operator + angka). Catat angkanya di tab Laporan — support Google Fi sering menanyakan ini, dan API publik iOS tidak bisa membacanya, jadi harus dicatat manual."
        ),
        ChecklistStep(
            id: "restart",
            title: "Restart iPhone",
            titleEN: "iPhone restarted",
            detail: "Matikan iPhone total, tunggu 30 detik, nyalakan lagi. Memaksa modem registrasi ulang dari nol."
        ),
        ChecklistStep(
            id: "wifi-calling",
            title: "Wi-Fi Calling ON (bukan pengganti sinyal)",
            titleEN: "Wi-Fi Calling turned ON (not a substitute for cellular signal)",
            detail: "Settings > Cellular > line Google Fi > Wi-Fi Calling > nyalakan, isi alamat darurat AS bila diminta. Ini hanya telepon/SMS lewat Wi-Fi — tidak memberi sinyal seluler dan tidak membuka registrasi roaming. Dicatat di sini karena support biasanya menanyakannya."
        ),
        ChecklistStep(
            id: "reset-network",
            title: "Reset Network Settings",
            titleEN: "Reset Network Settings performed",
            detail: "Settings > General > Transfer or Reset iPhone > Reset > Reset Network Settings. Langkah terakhir sebelum menyerah soal setting lokal.",
            warning: "Semua password Wi-Fi tersimpan, pairing Bluetooth, dan setting VPN akan hilang."
        ),
        ChecklistStep(
            id: "fi-app-status",
            title: "Cek status line di app Google Fi",
            titleEN: "Line status checked in the Google Fi app (active, Service outside US ON)",
            detail: "Buka app Google Fi: pastikan line tampil aktif, Service outside US ON, dan tidak ada peringatan suspend/aktivasi. Kalau di app aktif tapi iPhone SOS, masalahnya di izin registrasi jaringan, bukan paket."
        )
    ]

    static func checkedIDs() -> Set<String> {
        let stored = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        return Set(stored.split(separator: ",").map(String.init))
    }
}
