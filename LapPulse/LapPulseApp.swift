import SwiftData
import SwiftUI

@main
struct LapPulseApp: App {
    @State private var storeManager = StoreManager()
    @State private var swimRepo = SwimRepository()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(storeManager)
                .environment(swimRepo)
        }
        .modelContainer(for: [SwimWorkoutOverride.self, ManualSwimRecord.self])
    }
}
