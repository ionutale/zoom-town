import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        switch model.route {
        case .profiles:
            ProfilePicker(model: model)
        case .garage:
            GarageView(model: model)
        case .race:
            RaceView(
                session: model.raceSession,
                flow: model.activeProfile == nil ? nil : model.raceFlow
            )
        case .settings:
            SettingsView(model: model)
        }
    }
}
