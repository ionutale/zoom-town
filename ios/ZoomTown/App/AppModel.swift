import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    var route: AppRoute

    /// The race the `.race` route shows. Tasks 10 and later reuse this session
    /// for the garage-to-race hand-off; the DEBUG demo starts it up front.
    var raceSession = RaceSession()

    init(route: AppRoute? = nil) {
        if let route {
            self.route = route
            return
        }
        #if DEBUG
        // The race screen can be exercised before the profile, garage and
        // tutorial screens land in Task 10.
        if ProcessInfo.processInfo.arguments.contains("-race-demo") {
            self.route = .race
            raceSession.start(track: TrackCatalog.def(for: .sunnyTown), car: .bear)
            return
        }
        #endif
        self.route = .profiles
    }
}
