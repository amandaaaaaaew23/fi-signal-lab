import SwiftUI

struct ChecklistView: View {
    @EnvironmentObject private var sessionLog: SessionLog
    @AppStorage(ChecklistData.defaultsKey) private var storedChecks: String = ""

    private var steps: [ChecklistStep] { ChecklistData.steps }

    private var checkedIDs: Set<String> {
        Set(storedChecks.split(separator: ",").map(String.init))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Centang tiap langkah yang sudah dicoba. Tersimpan otomatis di iPhone ini dan ikut masuk laporan support di tab Laporan.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ProgressView(value: Double(checkedIDs.count),
                                 total: Double(steps.count)) {
                        Text("\(checkedIDs.count) dari \(steps.count) langkah")
                            .font(.footnote)
                    }
                }

                ForEach(steps) { step in
                    Section {
                        Button {
                            toggle(step)
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: checkedIDs.contains(step.id)
                                      ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(checkedIDs.contains(step.id) ? .green : .secondary)
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(step.title)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(step.detail)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                    if let warning = step.warning {
                                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                                            .font(.footnote)
                                            .foregroundStyle(.orange)
                                    }
                                }
                            }
                        }
                    }
                }

                Section {
                    Button {
                        openAppSettings()
                        sessionLog.add("Membuka Settings dari checklist")
                    } label: {
                        Label("Buka Settings", systemImage: "gearshape")
                    }
                    Button(role: .destructive) {
                        storedChecks = ""
                        sessionLog.add("Checklist direset")
                    } label: {
                        Label("Reset checklist", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .navigationTitle("Checklist")
        }
    }

    private func toggle(_ step: ChecklistStep) {
        var ids = checkedIDs
        if ids.contains(step.id) {
            ids.remove(step.id)
            sessionLog.add("Checklist dibatalkan: \(step.title)")
        } else {
            ids.insert(step.id)
            sessionLog.add("Checklist selesai: \(step.title)")
        }
        storedChecks = ids.sorted().joined(separator: ",")
    }
}
