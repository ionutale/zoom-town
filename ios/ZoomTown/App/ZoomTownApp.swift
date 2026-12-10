import SwiftUI

@main
@MainActor
struct ZoomTownApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}
