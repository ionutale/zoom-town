@preconcurrency import GameKit
import SwiftUI

/// Apple's standard Game Center dashboard.
///
/// The app ships no custom leaderboard or achievement UI: player names, scores
/// and badges stay inside Apple's own screen, and the game never displays them.
/// The Settings row presents this as a sheet; the child can close it at any
/// time and the game behind is untouched.
struct GameCenterView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> GKGameCenterViewController {
        let controller = GKGameCenterViewController(state: .dashboard)
        controller.gameCenterDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(
        _ controller: GKGameCenterViewController,
        context: Context
    ) {}

    final class Coordinator: NSObject, GKGameCenterControllerDelegate {
        // `DismissAction` is main-actor isolated. The coordinator only exists
        // for Apple's dashboard, whose delegate callback arrives on the main
        // thread; the closure below asserts that isolation.
        private nonisolated(unsafe) let dismiss: DismissAction

        init(dismiss: DismissAction) {
            self.dismiss = dismiss
        }

        nonisolated func gameCenterViewControllerDidFinish(
            _ gameCenterViewController: GKGameCenterViewController
        ) {
            let action = dismiss
            MainActor.assumeIsolated {
                action()
            }
        }
    }
}
