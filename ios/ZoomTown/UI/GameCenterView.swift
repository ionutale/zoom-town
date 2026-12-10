@preconcurrency import GameKit
import SwiftUI
import UIKit

/// Presents a GameKit sign-in controller over whatever screen is on top.
///
/// Only called after an explicit Settings tap, so a launch never shows sign-in
/// UI. GameKit hands the controller through `authenticateHandler` and expects
/// the app to present it to complete initialization.
@MainActor
enum GameCenterPresenter {
    static func present(_ controller: UIViewController) {
        guard let top = topViewController() else { return }
        top.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = (scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first)?
            .rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        if let navigation = top as? UINavigationController {
            return navigation.visibleViewController ?? navigation
        }
        if let tabs = top as? UITabBarController {
            return tabs.selectedViewController ?? tabs
        }
        return top
    }
}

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
        // `DismissAction` is main-actor isolated but Sendable. GameKit's
        // delegate callback arrives on the main thread; the closure asserts
        // that isolation before dismissing.
        private let dismiss: DismissAction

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
