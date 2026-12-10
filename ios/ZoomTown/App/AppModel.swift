import Observation

@MainActor
@Observable
final class AppModel {
    var route: AppRoute

    init(route: AppRoute = .profiles) {
        self.route = route
    }
}
