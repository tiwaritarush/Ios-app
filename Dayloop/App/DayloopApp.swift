import SwiftData
import SwiftUI

@main
struct DayloopApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [TodoItem.self, TrackerPlan.self, TrackerDay.self])
    }
}
