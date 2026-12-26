import SwiftUI

@main
struct FiSignalLabApp: App {
    @StateObject private var sessionLog = SessionLog()
    @StateObject private var networkTestStore = NetworkTestStore()
    @StateObject private var bundleExperimentStore = BundleExperimentStore()
    @StateObject private var combinedExperimentStore = CombinedExperimentStore()
    @StateObject private var investigationStore = InvestigationStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(sessionLog)
                .environmentObject(networkTestStore)
                .environmentObject(bundleExperimentStore)
                .environmentObject(combinedExperimentStore)
                .environmentObject(investigationStore)
        }
    }
}
