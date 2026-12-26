import Foundation

/// Konfigurasi satu APN untuk payload `com.apple.cellular`.
/// Key yang dipakai hanya yang terdokumentasi publik Apple:
/// Name, AuthenticationType (PAP/CHAP), Username, Password,
/// ProxyServer, ProxyPort. Payload ini TIDAK punya field MMSC,
/// APN hotspot terpisah, MCC/MNC, atau tipe APN (mis. "ims") —
/// nilai seperti itu hanya bisa diisi manual di Settings bila
/// menu Cellular Data Network muncul.
struct APNConfig: Equatable {
    var apn: String = ""
    var username: String = ""
    var password: String = ""
    var proxy: String = ""
    var port: String = ""
    var authType: String = "CHAP"

    /// Daftar masalah validasi (Bahasa Indonesia). Kosong = valid.
    func validationErrors() -> [String] {
        var errors: [String] = []
        let apn = self.apn.trimmingCharacters(in: .whitespaces)
        let proxy = self.proxy.trimmingCharacters(in: .whitespaces)
        let port = self.port.trimmingCharacters(in: .whitespaces)

        if apn.isEmpty {
            errors.append("APN wajib diisi.")
        } else {
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_"))
            if apn.unicodeScalars.contains(where: { !allowed.contains($0) }) {
                errors.append("APN hanya boleh huruf, angka, titik, strip, underscore — tanpa spasi.")
            }
            if apn.hasPrefix(".") || apn.hasSuffix(".") || apn.contains("..") {
                errors.append("Format APN tidak valid (titik di awal/akhir atau dobel).")
            }
            if apn.count > 100 {
                errors.append("APN terlalu panjang (maks 100 karakter).")
            }
        }

        // Apple: username/password APN maks 64 karakter.
        if username.count > 64 {
            errors.append("Username maks 64 karakter (batas iOS).")
        }
        if password.count > 64 {
            errors.append("Password maks 64 karakter (batas iOS).")
        }
        if !password.isEmpty && username.trimmingCharacters(in: .whitespaces).isEmpty {
            errors.append("Password diisi tapi username kosong — isi username atau kosongkan password.")
        }

        if proxy.isEmpty != port.isEmpty {
            errors.append("Proxy dan port harus diisi berdua atau dikosongkan berdua.")
        }
        if !proxy.isEmpty {
            if proxy.contains(" ") || proxy.contains("/") || proxy.contains(":") {
                errors.append("Proxy harus alamat host/IP saja, tanpa spasi, tanpa skema (http://), tanpa port.")
            }
        }
        if !port.isEmpty {
            if let value = Int(port) {
                if !(1...65535).contains(value) {
                    errors.append("Port harus 1–65535.")
                }
            } else {
                errors.append("Port harus angka.")
            }
        }

        if authType != "PAP" && authType != "CHAP" {
            errors.append("AuthenticationType harus PAP atau CHAP.")
        }
        return errors
    }

    var isValid: Bool { validationErrors().isEmpty }

    /// Dictionary APN siap masuk plist. Field kosong tidak ditulis.
    func plistDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "Name": apn.trimmingCharacters(in: .whitespaces),
            "AuthenticationType": authType
        ]
        let user = username.trimmingCharacters(in: .whitespaces)
        if !user.isEmpty { dict["Username"] = user }
        if !password.isEmpty { dict["Password"] = password }
        let proxy = self.proxy.trimmingCharacters(in: .whitespaces)
        if !proxy.isEmpty { dict["ProxyServer"] = proxy }
        if let portValue = Int(port.trimmingCharacters(in: .whitespaces)) {
            dict["ProxyPort"] = portValue
        }
        return dict
    }
}

/// Preset profil APN. Tiap preset membawa label sumber apa adanya —
/// tidak ada preset yang diklaim lebih resmi dari buktinya.
struct APNPreset: Identifiable {
    let id: String
    let title: String
    let sourceNote: String
    let config: APNConfig
    let fileName: String
    let identifierSuffix: String

    static let all: [APNPreset] = [
        APNPreset(
            id: "h2g2",
            title: "Google Fi data — h2g2",
            sourceNote: "APN data resmi Google Fi untuk iPhone (Google Fi Help). Ini preset utama.",
            config: APNConfig(apn: "h2g2"),
            fileName: "GoogleFi-APN-h2g2.mobileconfig",
            identifierSuffix: "h2g2"
        ),
        APNPreset(
            id: "h2g2-t",
            title: "Google Fi hotspot — h2g2-t (eksperimen sebagai APN data)",
            sourceNote: "h2g2-t adalah APN Personal Hotspot resmi Google Fi (Google Fi Help). Profil ini menjadikannya APN data — itu eksperimen, bukan rekomendasi resmi Google. Payload .mobileconfig tidak bisa mengatur APN hotspot terpisah.",
            config: APNConfig(apn: "h2g2-t"),
            fileName: "GoogleFi-APN-h2g2-t.mobileconfig",
            identifierSuffix: "h2g2t"
        ),
        APNPreset(
            id: "ims",
            title: "IMS — ims (eksperimen, bukan resmi Google untuk iPhone)",
            sourceNote: "APN \"ims\" tercatat di database APN Android pihak ketiga untuk Google Fi (entri tipe ims), BUKAN dokumentasi resmi Google untuk iPhone. Payload iOS tidak punya field tipe APN, jadi profil ini hanya mengganti APN data menjadi \"ims\" dan bisa membuat data mati total. Hanya untuk eksperimen tercatat, hapus profil bila tidak membantu.",
            config: APNConfig(apn: "ims"),
            fileName: "GoogleFi-APN-ims.mobileconfig",
            identifierSuffix: "ims"
        )
    ]
}

/// Generator profil konfigurasi APN.
/// Profil APN hanya mengatur jalur data SETELAH registrasi diterima —
/// TIDAK memperbaiki No Service/SOS, karena registrasi adalah
/// autentikasi SIM yang diputuskan server operator (HLR).
enum APNProfile {
    static let apnName = "h2g2"

    static func makeProfileData(config: APNConfig,
                                displayName: String,
                                identifierSuffix: String,
                                profileUUID: UUID = UUID(),
                                cellularUUID: UUID = UUID()) throws -> Data {
        let apn = config.plistDictionary()
        let cellularPayload: [String: Any] = [
            "PayloadType": "com.apple.cellular",
            "PayloadVersion": 1,
            "PayloadIdentifier": "com.bayybays.fisignallab.apn.\(identifierSuffix).cellular",
            "PayloadUUID": cellularUUID.uuidString,
            "PayloadDisplayName": displayName,
            "PayloadDescription": "APN: \(config.apn)",
            "AttachAPN": apn,
            "APNs": [apn]
        ]
        let profile: [String: Any] = [
            "PayloadType": "Configuration",
            "PayloadVersion": 1,
            "PayloadIdentifier": "com.bayybays.fisignallab.apn.\(identifierSuffix)",
            "PayloadUUID": profileUUID.uuidString,
            "PayloadDisplayName": "FiSignalLab — \(displayName)",
            "PayloadDescription": "Profil APN dibuat oleh FiSignalLab. Hanya mengatur data; tidak memperbaiki No Service/SOS dan tidak membuka registrasi roaming.",
            "PayloadOrganization": "FiSignalLab",
            "PayloadRemovalDisallowed": false,
            "PayloadContent": [cellularPayload]
        ]
        return try PropertyListSerialization.data(
            fromPropertyList: profile, format: .xml, options: 0)
    }

    /// Kompatibilitas v1: profil h2g2 standar.
    static func makeProfileData(profileUUID: UUID = UUID(),
                                cellularUUID: UUID = UUID()) throws -> Data {
        try makeProfileData(config: APNConfig(apn: apnName),
                            displayName: "Google Fi APN (h2g2)",
                            identifierSuffix: "h2g2",
                            profileUUID: profileUUID,
                            cellularUUID: cellularUUID)
    }

    /// Validasi plist: parse balik hasil generate dan cek struktur dasar.
    /// Mengembalikan nil bila valid, atau pesan masalahnya.
    static func plistValidationProblem(_ data: Data) -> String? {
        var format = PropertyListSerialization.PropertyListFormat.xml
        guard let object = try? PropertyListSerialization.propertyList(
                from: data, options: [], format: &format),
              let root = object as? [String: Any] else {
            return "Hasil generate bukan plist yang bisa dibaca ulang."
        }
        guard root["PayloadType"] as? String == "Configuration" else {
            return "PayloadType root bukan Configuration."
        }
        guard let content = root["PayloadContent"] as? [[String: Any]],
              let cellular = content.first,
              cellular["PayloadType"] as? String == "com.apple.cellular" else {
            return "PayloadContent tidak berisi payload com.apple.cellular."
        }
        guard let apns = cellular["APNs"] as? [[String: Any]],
              let first = apns.first,
              let name = first["Name"] as? String, !name.isEmpty else {
            return "APNs kosong atau tanpa Name."
        }
        return nil
    }

    static func previewText(config: APNConfig,
                            displayName: String,
                            identifierSuffix: String) -> String {
        do {
            let data = try makeProfileData(config: config,
                                           displayName: displayName,
                                           identifierSuffix: identifierSuffix)
            if let problem = plistValidationProblem(data) {
                return "Plist tidak valid: \(problem)"
            }
            return String(data: data, encoding: .utf8) ?? "(pratinjau tidak tersedia)"
        } catch {
            return "Gagal membuat profil: \(error.localizedDescription)"
        }
    }

    static func previewText() -> String {
        previewText(config: APNConfig(apn: apnName),
                    displayName: "Google Fi APN (h2g2)",
                    identifierSuffix: "h2g2")
    }

    /// Tulis .mobileconfig ke folder sementara, kembalikan URL-nya untuk di-share.
    /// Melempar error bila plist hasil generate tidak lolos validasi parse-back.
    static func writeTemporaryProfile(config: APNConfig,
                                      displayName: String,
                                      identifierSuffix: String,
                                      fileName: String) throws -> URL {
        let data = try makeProfileData(config: config,
                                       displayName: displayName,
                                       identifierSuffix: identifierSuffix)
        if let problem = plistValidationProblem(data) {
            throw NSError(domain: "FiSignalLab.APNProfile", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: problem])
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(fileName)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func writeTemporaryProfile() throws -> URL {
        try writeTemporaryProfile(config: APNConfig(apn: apnName),
                                  displayName: "Google Fi APN (h2g2)",
                                  identifierSuffix: "h2g2",
                                  fileName: "GoogleFi-APN-h2g2.mobileconfig")
    }
}
