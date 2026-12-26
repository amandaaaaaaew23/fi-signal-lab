import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            EngineHomeView()
                .tabItem { Label("Fi Engine", systemImage: "cpu") }
            DashboardView()
                .tabItem { Label("Diagnosis", systemImage: "antenna.radiowaves.left.and.right") }
            NetworkTestView()
                .tabItem { Label("Tes Operator", systemImage: "timer") }
            BundleExperimentView()
                .tabItem { Label("Eksperimen", systemImage: "flask") }
            RegistrationDissectionView()
                .tabItem { Label("Bedah", systemImage: "waveform.path.ecg") }
            ChecklistView()
                .tabItem { Label("Checklist", systemImage: "checklist") }
            APNProfileView()
                .tabItem { Label("APN", systemImage: "doc.badge.gearshape") }
            SupportReportView()
                .tabItem { Label("Laporan", systemImage: "doc.text") }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(SessionLog())
        .environmentObject(NetworkTestStore())
        .environmentObject(BundleExperimentStore())
        .environmentObject(CombinedExperimentStore())
        .environmentObject(InvestigationStore())
}
