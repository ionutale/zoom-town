import UIKit

/// The four haptic intents the game uses. They match SPEC 5.2: light for
/// buttons, medium for a balloon pickup and a boost, soft for a bump or rail,
/// success for the trophy.
enum HapticEvent: Sendable {
    case light
    case medium
    case soft
    case success
}

/// A test seam. Production uses the system generators; tests record events.
@MainActor
protocol HapticFeedback: AnyObject {
    func play(_ event: HapticEvent)
}

/// The game's haptics facade.
///
/// Every call is fire-and-forget: generators never throw and a device without
/// haptics (or the simulator) simply does nothing. Haptics never gate input,
/// audio, the simulation or a screen transition.
@MainActor
enum Haptics {
    private static var feedback: any HapticFeedback = SystemHapticFeedback()

    /// Replaces the backend. Only tests call this; the app keeps the system
    /// feedback for its whole lifetime.
    static func use(_ feedback: any HapticFeedback) {
        self.feedback = feedback
    }

    static func light() {
        feedback.play(.light)
    }

    static func medium() {
        feedback.play(.medium)
    }

    static func soft() {
        feedback.play(.soft)
    }

    static func success() {
        feedback.play(.success)
    }
}

/// The UIKit implementation. Impact generators are prepared once at launch so
/// the first tap has no warm-up delay; a missing haptic engine is a no-op.
@MainActor
final class SystemHapticFeedback: HapticFeedback {
    private let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let softGenerator = UIImpactFeedbackGenerator(style: .soft)
    private let successGenerator = UINotificationFeedbackGenerator()

    init() {
        lightGenerator.prepare()
        mediumGenerator.prepare()
        softGenerator.prepare()
        successGenerator.prepare()
    }

    func play(_ event: HapticEvent) {
        switch event {
        case .light:
            lightGenerator.impactOccurred()
            lightGenerator.prepare()
        case .medium:
            mediumGenerator.impactOccurred()
            mediumGenerator.prepare()
        case .soft:
            softGenerator.impactOccurred()
            softGenerator.prepare()
        case .success:
            successGenerator.notificationOccurred(.success)
            successGenerator.prepare()
        }
    }
}
