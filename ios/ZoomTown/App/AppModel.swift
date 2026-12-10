import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    var route: AppRoute

    init(route: AppRoute? = nil) {
        if let route {
            self.route = route
            return
        }
        #if DEBUG
        // Temporary debug entry for the Task 7 render spike. Task 8 replaces
        // the race route with the real HUD-owning screen.
        if ProcessInfo.processInfo.arguments.contains("-render-spike") {
            self.route = .race
            return
        }
        #endif
        self.route = .profiles
    }
}
