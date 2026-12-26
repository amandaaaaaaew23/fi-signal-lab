# FiSignalLab v3

Alat bantu iOS (SwiftUI, iOS 17+) untuk menghadapi line Google Fi yang tampil
**SOS / No Service di Indonesia** karena belum aktivasi+pakai di Amerika
Serikat. Kebutuhan yang dilayani: **sinyal seluler**, bukan Wi-Fi Calling.
Isi app: diagnosis jaringan/carrier, logger tes Manual Network Selection,
checklist, preset + editor profil APN, laporan lengkap untuk support
Google Fi (Inggris + Indonesia), dan penjelasan kenapa SOS.

## Batas jujur — baca dulu

Aplikasi iOS **non-jailbreak TIDAK bisa**:

- memaksa registrasi ke tower operator,
- mengubah baseband/IMS,
- spoof lokasi ke carrier,
- melewati syarat aktivasi Google Fi di Amerika Serikat.

Registrasi roaming diputuskan **server operator (HLR home network)**,
berdasarkan autentikasi SIM dan riwayat aktivasi/pemakaian line. Setting
lokal apa pun — APN, carrier bundle, profil konfigurasi — hanya mengatur
perilaku iPhone *setelah* registrasi diterima. Riset komunitas/GitHub juga
menunjukkan teknik publik seperti carrier bundle modifikasi (.ipcc)/
CarrierSelector, Nugget, TrollStore, lpac/OpenEUICC, dan klien IMS buatan
sendiri semuanya hanya mengubah setting lokal/manajemen eSIM; **tidak ada
yang bisa membuka registrasi roaming line yang belum aktivasi+pakai di AS**.

**Peringatan anti-scam:** klaim "bypass aktivasi Google Fi via
bundle/profile/jasa" adalah klaim palsu. Bundle/profile tidak bisa mengubah
keputusan HLR server operator.

FiSignalLab adalah **alat diagnosis + pencatat tes + profil APN + penyusun
laporan support**, bukan pemalsu sinyal. Tanpa private API, tanpa jailbreak,
tanpa manipulasi IMEI/SIM.

Kebijakan resmi Google Fi: layanan harus diaktifkan dan dipakai dulu di
Amerika Serikat — minimal 1 hari — sebelum digunakan di luar negeri, berlaku
untuk semua SIM termasuk eSIM.
Sumber: https://support.google.com/fi/answer/6157794

Jalur realistis mendapat sinyal seluler:

1. **Aktivasi + pakai di AS lewat HP fisik/host** — line diaktifkan dan
   dipakai minimal 1 hari di HP fisik yang benar-benar berada di AS (pergi
   sendiri, titip host/orang tepercaya, rental HP fisik AS yang bisa pasang
   eSIM sendiri), baru roaming.
2. **Minta Google Fi memeriksa provisioning line** — kirim laporan dari tab
   Laporan. Support bisa memastikan status aktivasi; mereka tidak bisa
   menembus syarat yang memang belum terpenuhi.
3. **Line lain untuk sinyal lokal** — SIM/eSIM Indonesia atau travel eSIM,
   sambil menunggu kesempatan aktivasi Fi di AS.

Wi-Fi Calling hanya telepon/SMS lewat Wi-Fi; bukan pengganti sinyal seluler
dan tidak membuka roaming.

## Fitur v2

1. **Diagnosis** — status jalur jaringan (`NWPathMonitor`), info carrier
   CoreTelephony (`serviceSubscriberCellularProviders`,
   `serviceCurrentRadioAccessTechnology`), status `CTCellularData`. Nilai
   kosong ditampilkan apa adanya sebagai "tidak tersedia dari API publik".
   Ada tombol Refresh, salin, share, dan link halaman **Kenapa SOS**.
2. **Tes Operator** (baru) — logger tes Manual Network Selection.
   Daftar operator: **Telkomsel, XL Axiata, Indosat Ooredoo** (partner
   roaming T-Mobile terdaftar di Indonesia per 31 Oktober 2026), ditambah
   Tri dan Smartfren (bukan partner terdaftar, ditandai apa adanya), plus
   entri bebas. Tiap tes mencatat operator, waktu mulai, timer berjalan
   (mm:ss, tetap akurat saat app di background dan tersimpan bila app
   tertutup di tengah tes), hasil pilihan (**Terhubung / SOS tetap /
   No Service / Ditolak / Tidak muncul di daftar**), dan catatan bebas.
   Riwayat tersimpan persisten (UserDefaults Codable), bisa dihapus per
   entri (geser kiri).
3. **Checklist** tersimpan — Data Roaming, Network Selection manual 3
   partner, APN `h2g2`, catat versi carrier bundle, restart, Wi-Fi Calling
   (diberi label bukan pengganti sinyal), Reset Network Settings (dengan
   peringatan), cek status line di app Google Fi. Status checklist ikut
   masuk laporan support.
4. **APN** — preset profil `.mobileconfig` + nilai resmi + editor manual:
   - Preset **h2g2** (APN data resmi Google Fi) — preset utama.
   - Preset **h2g2-t** (APN Personal Hotspot resmi Google Fi; menjadikannya
     APN data adalah eksperimen, bukan rekomendasi resmi).
   - Preset **ims** (eksperimen; tercatat di database APN Android pihak
     ketiga untuk Google Fi, **bukan** dokumentasi resmi Google untuk
     iPhone; payload iOS tidak punya field tipe APN, jadi profil ini hanya
     mengganti APN data menjadi `ims` dan bisa membuat data mati).
   - Kartu **nilai resmi Google Fi** untuk isi manual di Settings
     (Cellular Data/LTE/MMS APN `h2g2`, MMSC `http://m.fi.goog/mms/wapenc`,
     MMS Max Message Size `23456789`, Hotspot `h2g2-t`, MCC 310/MNC 260
     varian 310-240) dengan tombol salin per nilai. Payload
     `com.apple.cellular` publik tidak punya field MMSC/hotspot
     terpisah/MCC-MNC, jadi nilai itu tidak bisa dimasukkan ke profil.
   - **Editor APN manual**: APN, username, password, proxy, port, autentikasi
     PAP/CHAP → validasi input (format APN, port 1–65535, proxy+port
     berpasangan, username/password maks 64 karakter sesuai batas iOS) →
     generate `.mobileconfig` → validasi plist parse-back sebelum share.
   - Contoh file statis di repo: `GoogleFi-APN-h2g2.mobileconfig` dan
     `GoogleFi-APN-h2g2-t.mobileconfig`.
   - Hapus profil: Settings > General > VPN & Device Management > profil
     FiSignalLab > Remove Profile. Hanya satu payload cellular yang bisa
     terinstall dalam satu waktu.
5. **Laporan** (baru) — ekspor laporan lengkap untuk support Google Fi:
   gabungan diagnosis CoreTelephony/NWPathMonitor, riwayat tes network
   selection, status checklist, versi carrier bundle (dicatat manual dari
   Settings > General > About > Carrier, karena API publik tidak bisa
   membacanya), model perangkat + versi iOS (`UIDevice` + identifier model),
   timestamp dengan zona waktu. Dua versi: **Bahasa Inggris siap tempel ke
   support** dan **Bahasa Indonesia**. Share sheet + salin clipboard.
   Log sesi juga ada di tab ini.
6. **Kenapa SOS** (diperbarui, dibuka dari tab Diagnosis) — registrasi
   ditentukan server operator (HLR); apa yang bisa/tidak bisa diubah setting
   lokal (APN, carrier bundle, profile); vonis teknik publik
   (.ipcc/CarrierSelector, Nugget, TrollStore, lpac/OpenEUICC, klien IMS);
   peringatan anti-scam; kebijakan resmi aktivasi AS; jalur realistis sinyal.

Sumber nilai APN: Google Fi Help, halaman setup pesan iPhone
(https://support.google.com/fi/answer/6205096) — Cellular Data/LTE/MMS APN
`h2g2`, MMSC `http://m.fi.goog/mms/wapenc`, MMS Max Message Size `23456789`,
Personal Hotspot APN `h2g2-t`; Google menyatakan pengisian manual terutama
untuk iOS 16.3 ke bawah. MCC 310/MNC 260 (varian 310-240) dan APN `ims`
dari database APN pihak ketiga (apn.how), bukan dokumentasi resmi Google.
Key payload mengikuti dokumentasi publik Apple untuk `com.apple.cellular`
(Name, AuthenticationType, Username, Password, ProxyServer, ProxyPort).

## Modul Eksperimen Bundle (v3, baru)

Tab **Eksperimen** memandu dan mencatat tes swap carrier bundle memakai
tool desktop **CarrierSelector** lewat USB. Mode eksperimen terukur:
hipotesisnya flag lokal bundle ikut menghalangi registrasi; **belum
terbukti untuk Google Fi** dan bundle tidak berisi izin roaming sisi
server (HLR). Dites, diukur, revert bila gagal.

Sumber resmi yang dipakai (dibaca 27 Desember 2026):

- Repo + README CarrierSelector 7.1.1:
  https://github.com/carrierselector/CarrierSelector
- Release notes 7.1.1:
  https://github.com/carrierselector/CarrierSelector/blob/main/release-notes/v7.1.1.en.md

Syarat persis dari proyek: iOS **18.0+**, SIM fisik dan eSIM didukung,
bundle dipilih per line, tanpa jailbreak, bundle Apple-signed dari
IPSW/OTA dengan verifikasi tanda tangan P-384 + cek model/board/build.
Komputer: macOS 12+ (DMG Apple Silicon/Intel, ad-hoc signed, Gatekeeper
klik kanan > Open), Windows x64/ARM64 (perlu Apple Mobile Device
Service, folder `engine/` di samping .exe), Linux x64/ARM64 (perlu
usbmuxd + libusb, folder `engine/` di samping binary). Unduh hanya dari
Releases resmi dan verifikasi SHA-256 (`SHA256SUMS.txt`). Expert mode
mati secara default. Setiap penulisan butuh konfirmasi eksplisit;
pairing tidak otomatis. Sesudah apply iPhone reboot dan tool
memverifikasi profil (timeout 90 detik) serta melaporkan
rollback/penolakan. Revert: **Reset bindings (RESET)** mengembalikan
profil bawaan iOS. Proyek menyatakan software ini eksperimental: swap
bisa mengubah data, telepon, SMS, USSD, VoLTE, VoWiFi, 5G; operasi
risiko sendiri. Backup iPhone sebelum eksperimen tidak dinyatakan wajib
oleh proyek, tapi modul ini mewajibkannya di pre-flight.

Bundle target eksperimen pertama: bundle **keluarga T-Mobile AS versi
sama** dengan bundle saat ini (varian Wholesale/retail bila katalog
menawarkannya untuk line Fi), karena Fi berjalan di jaringan T-Mobile
MCC 310 MNC 260. Nama bundle Fi persisnya tidak dinyatakan proyek —
catat dari Settings > General > About > Carrier dan dari inspect tool
sebelum memilih.

Urutan tes persis:

1. **Baseline dulu**: tab Tes Operator, manual PLMN Telkomsel, XL
   Axiata, Indosat Ooredoo, catat hasil + durasi. Kembalikan Automatic.
2. Tab Eksperimen: isi pre-flight sampai lengkap (versi iOS, carrier
   bundle + APN saat ini, status line, baseline, backup, USB, baterai).
3. Di komputer: unduh + verifikasi CarrierSelector, hubungkan iPhone
   USB, inspect profil aktif, pilih line Fi saja, pilih bundle target
   kompatibel, apply + konfirmasi, tunggu reboot + verifikasi tool.
4. Verifikasi About > Carrier berubah, APN tetap `h2g2`, lalu mulai
   entri eksperimen di tab Eksperimen.
5. Tes ulang manual PLMN 3 operator, catat hasil + timer per operator
   di modul. Kembalikan Automatic sesudahnya.
6. **Revert bila gagal/APN-IMS rusak**: Reset bindings (RESET) di tool,
   verifikasi carrier kembali, APN `h2g2`, status line, tandai revert
   di modul.

## Modul Bedah Registrasi (v3)

Tab **Bedah** adalah sistem eksperimen untuk menemukan celah registrasi,
bukan vonis mustahil. Tiap percobaan menghasilkan data, cabang keputusan
menentukan langkah berikutnya dari hasil nyata di line kamu.

- **Field Test Mode iOS**: dial `*3001#12345#*` dari Phone > Keypad.
  Catat serving PLMN, reject cause bila tampil, RSRP (dBm), band.
  Ulangi saat memilih operator manual untuk Telkomsel/XL/Indosat.
  Kolom yang kosong di iOS modern dicatat apa adanya.
- **Arti reject cause LTE**: `#11` PLMN not allowed (operator tidak
  diizinkan untuk langganan), `#13` Roaming not allowed in this tracking
  area (izin roaming belum aktif), `#15` No suitable cells (masalah
  band/radio), `#17` Network failure (sementara, ulangi).
- **Matriks eksperimen berurutan** di app, tiap tahap ada hipotesis,
  langkah, data dicatat, cabang keputusan:
  1. Baseline manual PLMN 3 operator.
  2. Baca Field Test (reject cause menentukan lapis penolakan).
  3. Swap bundle CarrierSelector (tab Eksperimen).
  4. Tes ulang 3 operator, bandingkan dengan baseline.
  5. Varian APN/IMS (hanya bila ada operator Terhubung).
  6. Revert (Reset bindings), verifikasi kembali seperti baseline.
- **Logger gabungan**: satu entri mengikat tahap, operator, bundle
  sebelum/sesudah, APN, reject cause, serving PLMN, RSRP, band, hasil
  akhir, catatan. Ekspor laporan gabungan siap salin/share untuk
  dianalisis atau dikirim ke support.

Batas jujur tetap berlaku: app mencatat dan memandu, keputusan registrasi
ada di jaringan. Tapi struktur app ini memang dibangun untuk membedah
penolakan lapis demi lapis sampai celahnya ketemu atau terbukti tertutup
di sisi server dengan data, bukan asumsi.

## Cara tes Manual Network Selection di iPhone (langkah demi langkah)

Lakukan untuk tiap partner terdaftar: Telkomsel, XL Axiata, Indosat Ooredoo.

1. Pastikan **Data Roaming ON**: Settings > Cellular > line Google Fi >
   Data Roaming > ON.
2. Buka FiSignalLab > tab **Tes Operator**, pilih operator (mis. Telkomsel),
   tekan **Mulai tes**. Timer mulai berjalan.
3. Pindah ke Settings (tombol **Buka Settings** di app): Cellular > line
   Google Fi > **Network Selection** > matikan **Automatic**.
4. Tunggu daftar operator muncul, lalu pilih operator yang sama dengan yang
   dites. Kalau operatornya tidak muncul di daftar sama sekali, itu hasil
   "Tidak muncul di daftar".
5. Tetap di layar itu / perhatikan indikator sinyal di status bar. Tunggu
   **minimal 1–2 menit**. Catat apa yang terjadi: sinyal terhubung (nama
   operator + bar), tetap SOS, No Service, atau muncul penolakan/gagal
   registrasi.
6. Balik ke FiSignalLab. Timer menunjukkan lama menunggu (mm:ss). Pilih
   **Hasil** yang sesuai, isi catatan bebas bila perlu (mis. "muncul
   Telkomsel, dipilih, 90 detik tetap SOS"), tekan **Simpan hasil tes**.
7. Ulangi langkah 2–6 untuk XL Axiata dan Indosat Ooredoo.
8. Setelah selesai, kembalikan Network Selection ke **Automatic ON** agar
   iPhone tidak terkunci ke operator yang menolak.
9. Buka tab **Laporan**, catat versi carrier bundle dari Settings > General >
   About > Carrier, lalu salin laporan Bahasa Inggris untuk support
   Google Fi.

Catatan: app hanya mencatat observasi kamu; hasil registrasi sebenarnya
diputuskan jaringan. Catatan rapi 3 partner + durasi tunggu adalah bukti
yang paling berguna untuk support.

## Build IPA lewat GitHub Actions

1. Buat repo GitHub baru (mis. `fi-signal-lab`), push isi folder ini ke sana.
2. Buka tab **Actions** > workflow **Build FiSignalLab IPA (unsigned)** >
   **Run workflow** (workflow juga jalan otomatis tiap push ke
   `main`/`master`).
3. Workflow di `macos-15`: install XcodeGen (`brew install xcodegen`),
   generate `FiSignalLab.xcodeproj` dari `project.yml` (versi app 3.0,
   build 3, bundle ID `com.bayybays.fisignallab`, iOS 17.0), build unsigned
   arm64 (`CODE_SIGNING_ALLOWED=NO`), kemas `Payload/FiSignalLab.app`
   menjadi **`FiSignalLab-unsigned.ipa`**.
4. Unduh artifact **FiSignalLab-unsigned-ipa** dari halaman run Actions.

Build lokal (Mac + Xcode): `brew install xcodegen && xcodegen generate &&
open FiSignalLab.xcodeproj`. Info.plist digenerate XcodeGen dari
`project.yml` (tidak ada file Info.plist fisik di repo).

## Install IPA unsigned via AltStore / SideStore

IPA hasil Actions **belum ditandatangani** (unsigned). Tandatangani ulang
dengan Apple ID sendiri:

- **AltStore**: AltServer di komputer + iPhone tersambung, sideload IPA dari
  app AltStore. Sideload gratis berlaku 7 hari, lalu perlu refresh.
- **SideStore**: mirip AltStore, refresh bisa dari iPhone sendiri (butuh
  pairing file + VPN lokal SideStore).

Satu target, tanpa dependensi eksternal.

## Status verifikasi

- `project.yml` dan workflow YAML divalidasi lokal (parse YAML).
- Contoh `.mobileconfig` (h2g2 dan h2g2-t) divalidasi sebagai plist valid
  (python `plistlib`), termasuk struktur payload dan key APN.
- Kurung Swift seimbang dan grep private API bersih (cek lokal).
- **Compile Swift/IPA: UNVERIFIED** — proyek ini dikembangkan di Linux yang
  tidak bisa compile iOS. IPA baru terbukti ada setelah workflow GitHub
  Actions jalan dan artifact-nya terunduh; perilaku di perangkat (timer,
  share sheet, install profil) baru terbukti setelah diuji di iPhone.
