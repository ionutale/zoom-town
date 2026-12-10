import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        Group {
            switch model.route {
            case .profiles:
                ProfilePicker(model: model)
            case .garage:
                GarageView(model: model)
            case .race:
                RaceView(
                    session: model.raceSession,
                    flow: model.activeProfile == nil ? nil : model.raceFlow,
                    audio: model.audio
                )
            case .settings:
                SettingsView(model: model)
            }
        }
        // The first frame paints before 2.2 MB of samples are decoded. Audio
        // stays silent until a user gesture starts a race or a menu action.
        .task {
            await model.audio.preload()
        }
    }
}
