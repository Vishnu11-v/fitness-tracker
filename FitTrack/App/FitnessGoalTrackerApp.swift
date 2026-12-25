import SwiftUI

@main
struct FitnessGoalTrackerApp: App {
    @StateObject private var store = FitnessGoalStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
