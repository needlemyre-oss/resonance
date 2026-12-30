import SwiftUI

@main
struct ResonanceApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if model.hasOnboarded {
                    MainView(model: model)
                        .transition(.opacity)
                } else {
                    OnboardingView(model: model)
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(.dark)
            .tint(.white)
        }
    }
}
