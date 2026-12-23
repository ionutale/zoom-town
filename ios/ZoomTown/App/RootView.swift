import SwiftUI

struct RootView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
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

            // The trophy can be pending from a free-tier three-star run then a
            // purchase. It is shown once, above whichever screen is open.
            if model.pendingTrophy {
                TrophyView(
                    lang: model.settings.lang,
                    calm: model.settings.reducedMotion,
                    onClose: {
                        model.dismissPendingTrophy()
                    }
                )
            }
        }
        .environment(\.locale, Locale(identifier: model.settings.lang.rawValue))
        .sheet(
            isPresented: Binding(
                get: { model.showFullGame },
                set: { model.showFullGame = $0 }
            )
        ) {
            FullGameView(model: model)
        }
        // The first frame paints before 2.2 MB of samples are decoded. Audio
        // stays silent until a user gesture starts a race or a menu action.
        .task {
            await model.audio.preload()
        }
        // Game Center is optional: authenticate silently, flush any queued
        // badges and submit the active profile's best stars. Play never waits.
        .task {
            await model.startGameCenter()
        }
        #if DEBUG
        // App Preview recording: drives the seeded garage and race. A no-op
        // in every launch without `-ui-test-preview`.
        .task {
            await PreviewScenario.shared.run(model: model)
        }
        #endif
        // A refund or a Family Sharing purchase can settle while the app is in
        // the background. Re-read StoreKit on return instead of waiting for a
        // relaunch.
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else {
                // A slider drag can end as the app backgrounds; never lose the
                // last setting to the debounce window.
                model.commitSettings()
                return
            }
            model.syncCloud()
            Task { await model.refreshEntitlement() }
        }
    }
}
