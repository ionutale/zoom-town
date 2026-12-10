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
        // tutorial screens land in Task 10. `-race-demo-track <id>` opens any
        // web circuit; `-race-demo` stays as the Sunny Town shortcut.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-race-demo-track"),
           index + 1 < arguments.count,
           let id = TrackID(demoArgument: arguments[index + 1]) {
            self.route = .race
            raceSession.start(track: TrackCatalog.def(for: id), car: .bear)
            return
        }
        if arguments.contains("-race-demo") {
            self.route = .race
            raceSession.start(track: TrackCatalog.def(for: .sunnyTown), car: .bear)
            return
        }
        #endif
        self.route = .profiles
    }
}

#if DEBUG
private extension TrackID {
    /// Accepts the web ids (`sunny-town`) and the Swift case names
    /// (`sunnyTown`) so either form works from `simctl launch`.
    init?(demoArgument: String) {
        let key = demoArgument
            .lowercased()
            .filter { $0 != "-" && $0 != "_" }
        switch key {
        case "sunnytown":
            self = .sunnyTown
        case "parkloop":
            self = .parkLoop
        case "harbordash":
            self = .harborDash
        case "dinovalley":
            self = .dinoValley
        case "candyhills":
            self = .candyHills
        case "snowtown":
            self = .snowTown
        default:
            return nil
        }
    }
}
#endif
