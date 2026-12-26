import XCTest
@testable import FiSignalLab

final class InvestigationEngineTests: XCTestCase {

    private func entry(_ plmn: String, _ name: String,
                       rat: RATMode = .lteOnly,
                       result: NetworkTestResult = .sosRemains,
                       forbidden: Bool = false,
                       reject: String = "") -> ExperimentEntry {
        ExperimentEntry(plmnCode: plmn, operatorName: name, ratMode: rat,
                        result: result, forbiddenLabelSeen: forbidden,
                        rejectCause: reject)
    }

    private func assessment(_ result: DecisionResult,
                            _ id: HypothesisID) -> HypothesisAssessment {
        result.assessments.first { $0.id == id }!
    }

    // Koreksi pengguna: VoWiFi berhasil hanya bukti autentikasi IMS via Wi-Fi.
    func testVoWiFiSuccessOnlyEliminatesIMSCredentialFailure() {
        var inputs = CaseInputs()
        inputs.voWiFi = .success
        inputs.planRoaming = .included
        let result = DecisionEngine.evaluate(inputs: inputs, entries: [])
        XCTAssertEqual(assessment(result, .imsCredentialFailure).state, .eliminated)
        // Hipotesis provisioning roaming/IMSI TIDAK tereliminasi/dilemahkan oleh VoWiFi.
        XCTAssertNotEqual(assessment(result, .imsiRoamingProvisioning).state, .eliminated)
        XCTAssertTrue(assessment(result, .imsiRoamingProvisioning).adjustments.isEmpty)
        XCTAssertTrue(assessment(result, .provisioningInconsistency).adjustments.isEmpty)
        XCTAssertFalse(assessment(result, .roamingAuthorizationBar).adjustments
            .contains { $0.evidenceRef.contains("Wi-Fi Calling") })
    }

    func testSOSEliminatesAPNAsCause() {
        var inputs = CaseInputs()
        inputs.cellularObservation = .sos
        let result = DecisionEngine.evaluate(inputs: inputs, entries: [])
        XCTAssertEqual(assessment(result, .apnConfiguration).state, .eliminated)
    }

    func testUntestedHypothesesStayUntestedWithoutEvidence() {
        var inputs = CaseInputs()
        inputs.cellularObservation = .unknown
        inputs.firstUseInUS = true
        let result = DecisionEngine.evaluate(inputs: inputs, entries: [])
        XCTAssertEqual(assessment(result, .fplmnLock).state, .untested)
        XCTAssertEqual(assessment(result, .steeringOfRoaming).state, .untested)
        XCTAssertFalse(result.diagnosisIsConclusive)
    }

    func testAllPartnersRejectedLTE() {
        var inputs = CaseInputs()
        inputs.planRoaming = .included
        inputs.voWiFi = .success
        let entries = [
            entry("510-10", "Telkomsel"),
            entry("510-11", "XL Axiata"),
            entry("510-01", "Indosat Ooredoo")
        ]
        let result = DecisionEngine.evaluate(inputs: inputs, entries: entries)
        XCTAssertEqual(assessment(result, .partnerRestriction).state, .weakened)
        XCTAssertEqual(assessment(result, .roamingAuthorizationBar).state, .supported)
        XCTAssertEqual(assessment(result, .provisioningInconsistency).state, .supported)
        // Diagnosis jujur: belum bisa membedakan bar vs inconsistency.
        XCTAssertFalse(result.diagnosisIsConclusive)
        XCTAssertTrue(result.diagnosis.contains("provisioning inconsistency"))
        // Setiap penyesuaian menunjuk bukti spesifik.
        XCTAssertTrue(result.adjustments.allSatisfy { !$0.evidenceRef.isEmpty })
    }

    func testConnectedEliminatesRoamingBar() {
        var inputs = CaseInputs()
        inputs.planRoaming = .included
        let entries = [entry("510-10", "Telkomsel", result: .connected)]
        let result = DecisionEngine.evaluate(inputs: inputs, entries: entries)
        XCTAssertEqual(assessment(result, .roamingAuthorizationBar).state, .eliminated)
        XCTAssertTrue(result.diagnosisIsConclusive)
    }

    func testLTEvs5GDifferenceSupportsRATRestriction() {
        var inputs = CaseInputs()
        inputs.planRoaming = .included
        let entries = [
            entry("510-10", "Telkomsel", rat: .lteOnly, result: .connected),
            entry("510-10", "Telkomsel", rat: .fiveGOn, result: .sosRemains)
        ]
        let result = DecisionEngine.evaluate(inputs: inputs, entries: entries)
        XCTAssertEqual(assessment(result, .ratRestriction).state, .supported)
    }

    func testForbiddenLabelSupportsFPLMN() {
        let inputs = CaseInputs()
        let entries = [entry("510-10", "Telkomsel", forbidden: true)]
        let result = DecisionEngine.evaluate(inputs: inputs, entries: entries)
        XCTAssertEqual(assessment(result, .fplmnLock).state, .supported)
    }

    func testRejectCauseParsingAndKnowledge() {
        XCTAssertEqual(KnowledgeEngine.parseRejectCause("#13")?.code, 13)
        XCTAssertEqual(KnowledgeEngine.parseRejectCause("cause 11")?.name, "PLMN not allowed")
        XCTAssertNil(KnowledgeEngine.parseRejectCause(""))
        XCTAssertNil(KnowledgeEngine.parseRejectCause("#99"))
        XCTAssertEqual(KnowledgeEngine.hypotheses.count, HypothesisID.allCases.count)
    }

    func testNextExperimentAdaptsToEvidence() {
        var inputs = CaseInputs()
        // Plan belum dipastikan -> cek plan dulu.
        var result = DecisionEngine.evaluate(inputs: inputs, entries: [])
        XCTAssertTrue(result.nextExperiment.title.contains("plan"))
        // Plan beres, belum ada tes -> manual PLMN pertama.
        inputs.planRoaming = .included
        result = DecisionEngine.evaluate(inputs: inputs, entries: [])
        XCTAssertTrue(result.nextExperiment.title.contains("510-10"))
        // LTE 3 partner ditolak -> perbandingan 5G.
        let lte = [entry("510-10", "Telkomsel"), entry("510-11", "XL Axiata"),
                   entry("510-01", "Indosat Ooredoo")]
        result = DecisionEngine.evaluate(inputs: inputs, entries: lte)
        XCTAssertTrue(result.nextExperiment.title.contains("5G"))
        // LTE+5G lengkap + reject cause tercatat -> eskalasi pembeda.
        var full = lte
        for plmn in TargetPLMN.targets {
            full.append(entry(plmn.code, plmn.operatorName, rat: .fiveGOn, reject: "#13"))
        }
        result = DecisionEngine.evaluate(inputs: inputs, entries: full)
        XCTAssertTrue(result.nextExperiment.title.contains("Eskalasi"))
    }

    func testDuplicateDetectionAndComparison() {
        let store = InvestigationStore()
        let first = entry("510-10", "Telkomsel")
        store.addEntry(first)
        XCTAssertNotNil(store.duplicateWarning(for: entry("510-10", "Telkomsel")))
        XCTAssertNil(store.duplicateWarning(
            for: entry("510-10", "Telkomsel", rat: .fiveGOn)))
        let lines = InvestigationStore.compare(
            first, entry("510-10", "Telkomsel", rat: .fiveGOn, result: .connected))
        XCTAssertTrue(lines.contains { $0.contains("RAT") && $0.contains("beda") })
        XCTAssertTrue(lines.contains { $0.contains("Hasil") && $0.contains("beda") })
        store.deleteEntry(first)
    }

    func testExportsContainEvidence() {
        let store = InvestigationStore()
        var e = entry("510-11", "XL Axiata", reject: "#13")
        e.note = "tes, dengan koma"
        store.addEntry(e)
        let csv = store.exportCSV()
        XCTAssertTrue(csv.contains("510-11"))
        XCTAssertTrue(csv.contains("\"tes, dengan koma\""))
        let json = store.exportJSON()
        XCTAssertTrue(json.contains("510-11"))
        let txt = store.exportTXT()
        XCTAssertTrue(txt.contains("Technical Evidence Report"))
        XCTAssertTrue(txt.contains("belum teruji") || txt.contains("Belum teruji"))
        store.deleteEntry(e)
    }

    func testSupportReportHasSixQuestionsAndHonestVoWiFi() {
        var inputs = CaseInputs()
        inputs.planName = "Unlimited Premium"
        inputs.planRoaming = .included
        inputs.voWiFi = .success
        let report = SupportEscalation.report(
            inputs: inputs,
            entries: [entry("510-10", "Telkomsel", reject: "#13")],
            baselines: [], deviceModel: "iPhone", iosVersion: "27.3")
        for question in SupportEscalation.technicalQuestions {
            XCTAssertTrue(report.contains(question), "missing: \(question)")
        }
        XCTAssertTrue(report.contains("only proves IMS authentication"))
        XCTAssertTrue(report.contains("510-10"))
        XCTAssertFalse(report.contains("support has already"))
    }

    func testBaselineDiff() {
        var a = BaselineSnapshot()
        a.carrierName = "Google Fi"; a.apn = "h2g2"
        var b = BaselineSnapshot()
        b.carrierName = "Google Fi"; b.apn = "h2g2-t"
        let changes = b.diff(against: a)
        XCTAssertEqual(changes.count, 1)
        XCTAssertTrue(changes[0].contains("APN"))
    }
}
