import Foundation

// MARK: - Advanced Support Escalation Engine
// Generator laporan teknis Inggris untuk Google Fi support. Hanya fakta yang
// dicatat; tidak mengklaim support sudah mengubah apa pun. VoWiFi berhasil
// dinyatakan apa adanya: bukti autentikasi IMS via Wi-Fi, bukan bukti
// provisioning roaming normal.

enum SupportEscalation {
    static let technicalQuestions: [String] = [
        "Is international roaming barred at the HSS/UDM level for this subscription?",
        "Is the first-use-in-US restriction still active on this subscription?",
        "Is the IMSI correctly provisioned for international roaming?",
        "Can the roaming entitlement be refreshed?",
        "Can the subscription be re-provisioned?",
        "Which Indonesian roaming partners are authorized for this plan?"
    ]

    static func report(inputs: CaseInputs,
                       entries: [ExperimentEntry],
                       baselines: [BaselineSnapshot],
                       deviceModel: String,
                       iosVersion: String) -> String {
        var lines: [String] = []
        lines.append("Subject: Google Fi eSIM cannot register on Indonesian roaming partners — request HSS/UDM provisioning check")
        lines.append("")
        lines.append("Hello Google Fi Support,")
        lines.append("")
        lines.append("My Google Fi eSIM is installed and shows Active, but the line cannot register on any Indonesian cellular network (SOS / No Service). I have not yet completed first activation/use in the United States. Please check the subscription provisioning and tell me exactly which restriction is rejecting roaming registration.")
        lines.append("")
        lines.append("Account and line")
        lines.append("- Exact plan: \(inputs.planName.isEmpty ? "(fill in exact plan name)" : inputs.planName)")
        lines.append("- Plan includes international roaming: \(planRoamingEN(inputs.planRoaming))")
        lines.append("- Account activation status: \(inputs.activationStatus)")
        lines.append("- eSIM status: \(inputs.esimStatus)")
        lines.append("- First use in the US completed: \(inputs.firstUseInUS ? "yes" : "no")")
        lines.append("- Device: \(deviceModel), iOS \(iosVersion)")
        lines.append("- Carrier bundle version: \(inputs.carrierBundleVersion.isEmpty ? "(fill in from Settings > General > About > Carrier)" : inputs.carrierBundleVersion)")
        lines.append("- APN configured: \(inputs.apnCurrent)")
        lines.append("")
        lines.append("Wi-Fi Calling test")
        lines.append("- Result: \(voWiFiEN(inputs.voWiFi))")
        lines.append("- Note: I understand Wi-Fi Calling success only proves IMS authentication over Wi-Fi works; it does not prove roaming provisioning is correct.")
        lines.append("")
        lines.append("Cellular observation")
        lines.append("- Current cellular status: \(inputs.cellularObservation.label)")
        lines.append("")
        lines.append("Manual PLMN registration tests (Asia/Jakarta time)")
        if entries.isEmpty {
            lines.append("- No structured tests recorded yet.")
        } else {
            for e in entries.sorted(by: { $0.timestamp < $1.timestamp }) {
                var line = "- \(WIBTime.string(e.timestamp)) — \(e.plmnCode) \(e.operatorName), \(e.ratMode.rawValue): \(e.result.labelEN)"
                if e.forbiddenLabelSeen { line += "; operator shown as Forbidden" }
                if e.durationSeconds > 0 { line += "; waited \(e.durationSeconds)s" }
                if !e.rejectCause.isEmpty { line += "; Field Test reject cause \(e.rejectCause)" }
                if !e.band.isEmpty { line += "; band \(e.band)" }
                if !e.rsrp.isEmpty { line += "; RSRP \(e.rsrp)" }
                if !e.note.isEmpty { line += "; note: \(e.note)" }
                lines.append(line)
            }
        }
        lines.append("")
        lines.append("LTE vs 5G comparison")
        lines.append(lteVs5GSummary(entries))
        lines.append("")
        if let latest = baselines.first {
            lines.append("Latest device snapshot (\(WIBTime.string(latest.timestamp)))")
            lines.append("- Carrier reported by iOS: \(latest.carrierName.isEmpty ? "not available from public API" : latest.carrierName)")
            lines.append("- MCC/MNC reported by iOS: \(latest.mcc.isEmpty ? "not available" : latest.mcc)/\(latest.mnc.isEmpty ? "not available" : latest.mnc)")
            lines.append("- Radio access technology: \(latest.radioAccessTechnology.isEmpty ? "not available" : latest.radioAccessTechnology)")
            lines.append("")
        }
        lines.append("Suspected issue")
        lines.append("The account/line appears Active with international service enabled, yet registration is rejected by all tested Indonesian partners. This looks like either the first-use-in-US roaming authorization restriction still being enforced, or a provisioning inconsistency between the Google Fi backend and the HSS/UDM subscription. Device-side evidence cannot distinguish these two; only your HSS/UDM check can.")
        lines.append("")
        lines.append("Specific questions")
        for (index, question) in technicalQuestions.enumerated() {
            lines.append("\(index + 1). \(question)")
        }
        lines.append("")
        lines.append("Please confirm in writing which restriction is active, and whether a roaming entitlement refresh or subscription re-provisioning can be performed. I will retest manual PLMN registration immediately after any change you confirm.")
        lines.append("")
        lines.append("Thank you.")
        return lines.joined(separator: "\n")
    }

    static func lteVs5GSummary(_ entries: [ExperimentEntry]) -> String {
        var lines: [String] = []
        for plmn in TargetPLMN.targets {
            let lte = entries.filter { $0.plmnCode == plmn.code && $0.ratMode == .lteOnly }
            let fg = entries.filter { $0.plmnCode == plmn.code && $0.ratMode != .lteOnly }
            func summary(_ list: [ExperimentEntry]) -> String {
                guard let last = list.sorted(by: { $0.timestamp < $1.timestamp }).last else {
                    return "not tested"
                }
                return "\(list.count) test(s), latest: \(last.result.labelEN)"
            }
            lines.append("- \(plmn.code) \(plmn.operatorName): LTE \(summary(lte)); 5G \(summary(fg))")
        }
        return lines.joined(separator: "\n")
    }

    private static func planRoamingEN(_ status: PlanRoamingStatus) -> String {
        switch status {
        case .unknown: return "not yet confirmed"
        case .included: return "yes"
        case .notIncluded: return "no"
        }
    }

    private static func voWiFiEN(_ status: VoWiFiStatus) -> String {
        switch status {
        case .unknown: return "not tested yet"
        case .success: return "successful (IMS authentication over Wi-Fi works)"
        case .failed: return "failed"
        }
    }
}
