import SwiftUI

@main
struct ResonanceWatchApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            WatchRootView(model: model)
        }
    }
}
