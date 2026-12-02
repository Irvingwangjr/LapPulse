import SwiftData
import SwiftUI

@main
struct LapPulseApp: App {
    @State private var storeManager = StoreManager()
    @State private var swimRepo = SwimRepository()
    @State private var profileStore = SwimmerProfileStore()

    init() {
        LapObservability.configureIfNeeded()
        LapTelemetry.track("app_launched")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(storeManager)
                .environment(swimRepo)
                .environment(profileStore)
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: [SwimWorkoutOverride.self, ManualSwimRecord.self])
    }
}
