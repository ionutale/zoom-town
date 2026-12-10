import Foundation
import GameKit
import UIKit

/// The Game Center contract the app talks to.
///
/// Authentication is optional and silent: the app never waits for it to show a
/// screen. Everything reported while signed out is queued and retried after a
/// later authentication.
@MainActor
protocol GameCenterServicing {
    var isAuthenticated: Bool { get }
    /// The controller GameKit offers when a sign-in can be completed. It is
    /// only presented after an explicit Settings tap, never at launch.
    var signInController: UIViewController? { get }
    func authenticate() async
    /// Presents a stored GameKit sign-in controller. A no-op when there is
    /// none, so a stalled authentication can never strand the Settings tap.
    func presentSignIn()
    func report(_ id: AchievementID)
    func submit(bestStars: Int)
}

/// The GameKit calls behind `GameCenterService`.
///
/// Tests inject a deterministic fake so the queue, score and no-account paths
/// can be proven without GameKit, the network or an Apple account.
@MainActor
protocol GameCenterBackend: AnyObject {
    var isAuthenticated: Bool { get }
    var signInController: UIViewController? { get }
    func authenticate() async
    func report(_ id: AchievementID) async throws
    func submit(bestStars: Int) async throws
}

/// Achievements and the one best-stars leaderboard.
///
/// The service is the only place that queues Game Center work. Reporting a
/// badge or a score never throws outward and never touches the save: a missing
/// account or a failed request leaves the same game for the child.
@MainActor
final class GameCenterService: GameCenterServicing {
    static let leaderboardID = AchievementCatalog.leaderboardID

    static let pendingAchievementsKey = "zoomtown.gamecenter.pending"
    static let reportedAchievementsKey = "zoomtown.gamecenter.reported"
    static let pendingScoreKey = "zoomtown.gamecenter.pendingScore"

    private let backend: GameCenterBackend
    private let defaults: UserDefaults
    private let present: @MainActor (UIViewController) -> Void
    private var isFlushing = false

    var isAuthenticated: Bool { backend.isAuthenticated }

    var signInController: UIViewController? { backend.signInController }

    init(
        backend: GameCenterBackend? = nil,
        defaults: UserDefaults = .standard,
        present: (@MainActor (UIViewController) -> Void)? = nil
    ) {
        self.backend = backend ?? GameKitBackend()
        self.defaults = defaults
        self.present = present ?? GameCenterPresenter.present
    }

    /// The leaderboard accepts 0–3 stars. A corrupt or future save cannot push
    /// an out-of-range score.
    static func score(bestStars: Int) -> Int {
        min(3, max(0, bestStars))
    }

    /// Achievements still waiting for Game Center, in report order.
    var pendingAchievements: [AchievementID] {
        rawPending.compactMap(AchievementID.init(rawValue:))
    }

    func authenticate() async {
        await backend.authenticate()
        guard backend.isAuthenticated else { return }
        await flushPending()
    }

    /// User-initiated only. GameKit passes its sign-in controller through the
    /// authentication handler; presenting it is what completes initialization,
    /// so dropping it would leave a signed-out child with a dead row.
    func presentSignIn() {
        guard let signInController else { return }
        present(signInController)
    }

    func report(_ id: AchievementID) {
        guard !reportedIDs.contains(id.rawValue) else { return }
        var pending = rawPending
        guard !pending.contains(id.rawValue) else { return }
        pending.append(id.rawValue)
        storePending(pending)
        flushIfPossible()
    }

    /// Keeps the highest best-stars value until Game Center accepts it. The
    /// leaderboard is per Apple account, so a lower value never replaces a
    /// higher one already waiting.
    func submit(bestStars: Int) {
        let score = Self.score(bestStars: bestStars)
        let stored = defaults.object(forKey: Self.pendingScoreKey) as? Int
        if score > (stored ?? -1) {
            defaults.set(score, forKey: Self.pendingScoreKey)
        }
        flushIfPossible()
    }

    /// Sends the waiting score and achievements. Failures stay queued and are
    /// retried on the next authentication; they never interrupt a race.
    func flushPending() async {
        guard !isFlushing, backend.isAuthenticated else { return }
        isFlushing = true
        defer { isFlushing = false }

        if let score = defaults.object(forKey: Self.pendingScoreKey) as? Int {
            do {
                try await backend.submit(bestStars: Self.score(bestStars: score))
                defaults.removeObject(forKey: Self.pendingScoreKey)
            } catch {
                // Keep the score for a later flush.
            }
        }

        while let raw = rawPending.first {
            guard let id = AchievementID(rawValue: raw) else {
                dropFirstPending()
                continue
            }
            do {
                try await backend.report(id)
            } catch {
                // Keep this badge and everything after it in order.
                break
            }
            markReported(id)
            dropFirstPending()
        }
    }

    // MARK: - Persistence

    private var rawPending: [String] {
        defaults.stringArray(forKey: Self.pendingAchievementsKey) ?? []
    }

    private var reportedIDs: Set<String> {
        Set(defaults.stringArray(forKey: Self.reportedAchievementsKey) ?? [])
    }

    private func storePending(_ ids: [String]) {
        if ids.isEmpty {
            defaults.removeObject(forKey: Self.pendingAchievementsKey)
        } else {
            defaults.set(ids, forKey: Self.pendingAchievementsKey)
        }
    }

    private func dropFirstPending() {
        storePending(Array(rawPending.dropFirst()))
    }

    private func markReported(_ id: AchievementID) {
        var reported = defaults.stringArray(forKey: Self.reportedAchievementsKey) ?? []
        guard !reported.contains(id.rawValue) else { return }
        reported.append(id.rawValue)
        defaults.set(reported, forKey: Self.reportedAchievementsKey)
    }

    private func flushIfPossible() {
        guard backend.isAuthenticated else { return }
        Task { [weak self] in
            await self?.flushPending()
        }
    }
}

/// The live GameKit implementation.
///
/// `authenticateHandler` is installed once and answered without presenting the
/// controller GameKit offers, so a launch is silent and playable. The Settings
/// Game Center row opens Apple's own dashboard, which handles a sign-in.
@MainActor
final class GameKitBackend: GameCenterBackend {
    private(set) var signInController: UIViewController?
    private var authWaiters: [CheckedContinuation<Void, Never>] = []
    private var hasAnswered = false
    private var isWatching = false

    var isAuthenticated: Bool { GKLocalPlayer.local.isAuthenticated }

    func authenticate() async {
        guard !GKLocalPlayer.local.isAuthenticated else { return }
        guard !hasAnswered else { return }

        await withCheckedContinuation { continuation in
            authWaiters.append(continuation)
            guard !isWatching else { return }
            isWatching = true
            GKLocalPlayer.local.authenticateHandler = { [weak self] controller, _ in
                // GameKit calls this handler on the main thread. The offered
                // controller is stored rather than presented so launch stays
                // silent; an explicit Settings tap can present it.
                MainActor.assumeIsolated {
                    self?.authenticationAnswered(with: controller)
                }
            }
        }
    }

    func report(_ id: AchievementID) async throws {
        let achievement = GKAchievement(identifier: id.rawValue)
        achievement.percentComplete = 100
        achievement.showsCompletionBanner = true
        try await GKAchievement.report([achievement])
    }

    func submit(bestStars: Int) async throws {
        try await GKLeaderboard.submitScore(
            bestStars,
            context: 0,
            player: GKLocalPlayer.local,
            leaderboardIDs: [GameCenterService.leaderboardID]
        )
    }

    private func authenticationAnswered(with controller: UIViewController?) {
        if let controller {
            signInController = controller
        }
        hasAnswered = true
        let waiters = authWaiters
        authWaiters.removeAll()
        for waiter in waiters {
            waiter.resume()
        }
    }
}
