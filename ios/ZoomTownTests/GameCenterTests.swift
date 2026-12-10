import Foundation
import Testing
import UIKit
@testable import ZoomTown

/// The optional Game Center layer: the race-to-achievement mapping, the
/// best-stars leaderboard score, the offline queue and the app wiring. Nothing
/// here talks to GameKit or the network; the fake backend stands in for it.
@Suite @MainActor struct GameCenterTests {
    // MARK: - Mapping

    @Test func achievementMappingMatchesRaceEvents() {
        let events = RaceEvents(
            balloons: 15,
            track: .snowTown,
            car: .polarBear,
            stars: 3,
            trophy: true,
            isFirstRace: true
        )

        #expect(events.achievements == [
            .firstRace,
            .eightBalloons,
            .threeStars,
            .snowDay,
            .snowPerfect,
            .snowplowRider,
            .trophy
        ])
    }

    @Test func anOrdinaryFirstRaceOnlyReportsWhatHappened() {
        let events = RaceEvents(
            balloons: 2,
            track: .sunnyTown,
            car: .bear,
            stars: 1,
            trophy: false,
            isFirstRace: true
        )

        #expect(events.achievements == [.firstRace])
    }

    @Test func eightBalloonsIsTheTwoStarBadge() {
        let events = RaceEvents(
            balloons: 8,
            track: .parkLoop,
            car: .bunny,
            stars: 2,
            trophy: false,
            isFirstRace: false
        )

        #expect(events.achievements == [.eightBalloons])
    }

    @Test func snowTownBadgesNeedSnowTown() {
        let snowy = RaceEvents(
            balloons: 0,
            track: .snowTown,
            car: .polarBear,
            stars: 1,
            trophy: false,
            isFirstRace: false
        )
        #expect(snowy.achievements == [.snowDay, .snowplowRider])

        let sunny = RaceEvents(
            balloons: 0,
            track: .sunnyTown,
            car: .polarBear,
            stars: 1,
            trophy: false,
            isFirstRace: false
        )
        #expect(sunny.achievements.isEmpty)
    }

    // MARK: - Leaderboard score

    @Test func leaderboardScoreIsBestStars() {
        #expect(GameCenterService.score(bestStars: 3) == 3)
        #expect(GameCenterService.score(bestStars: 2) == 2)
    }

    @Test func leaderboardScoreIsClampedToZeroThroughThree() {
        #expect(GameCenterService.score(bestStars: 9) == 3)
        #expect(GameCenterService.score(bestStars: -4) == 0)
    }

    @Test func leaderboardIdIsTheSpecifiedOne() {
        #expect(AchievementCatalog.leaderboardID == "zoomtown.beststars")
        #expect(GameCenterService.leaderboardID == "zoomtown.beststars")
    }

    // MARK: - Offline queue

    @Test func pendingAchievementsQueueAndFlush() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: false)
        let service = GameCenterService(backend: backend, defaults: defaults)

        service.report(.firstRace)
        service.report(.threeStars)
        service.report(.firstRace)

        #expect(backend.reported.isEmpty)
        #expect(service.pendingAchievements == [.firstRace, .threeStars])

        backend.isAuthenticated = true
        await service.authenticate()

        #expect(backend.reported == [.firstRace, .threeStars])
        #expect(service.pendingAchievements.isEmpty)
    }

    @Test func aFailedReportStaysQueuedForTheNextLaunch() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: true)
        backend.reportError = FakeGameCenterError.offline
        let service = GameCenterService(backend: backend, defaults: defaults)

        service.report(.trophy)
        await service.flushPending()

        #expect(service.pendingAchievements == [.trophy])
        #expect(backend.reported.isEmpty)

        // A relaunch reads the same queue and retries once Game Center is back.
        let relaunched = GameCenterService(backend: backend, defaults: defaults)
        backend.reportError = nil
        await relaunched.authenticate()

        #expect(backend.reported == [.trophy])
        #expect(relaunched.pendingAchievements.isEmpty)
    }

    @Test func aReportedAchievementIsNotReportedAgain() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: true)
        let service = GameCenterService(backend: backend, defaults: defaults)

        service.report(.snowDay)
        await service.flushPending()
        service.report(.snowDay)
        await service.flushPending()

        #expect(backend.reported == [.snowDay])
        #expect(service.pendingAchievements.isEmpty)
    }

    @Test func signedOutScoresWaitForAuthentication() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: false)
        let service = GameCenterService(backend: backend, defaults: defaults)

        service.submit(bestStars: 2)
        await service.flushPending()
        #expect(backend.submitted.isEmpty)
        #expect(service.isAuthenticated == false)

        backend.isAuthenticated = true
        await service.authenticate()

        #expect(backend.submitted == [2])
    }

    @Test func submittingKeepsTheHighestBestStars() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: true)
        let service = GameCenterService(backend: backend, defaults: defaults)

        service.submit(bestStars: 2)
        service.submit(bestStars: 1)
        await service.flushPending()

        #expect(backend.submitted == [2])
    }

    // MARK: - App wiring

    @Test func finishingARaceReportsEventsAndTheBestStars() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: true)
        let service = GameCenterService(backend: backend, defaults: defaults)

        let profile = makeProfile(
            stars: 0,
            car: .polarBear,
            track: .snowTown,
            trophySeen: false
        )
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .full),
            gameCenter: service
        )
        model.selectProfile(slot: 0)

        // Starting through the model sets the session's track and car; the
        // empty field gives the one-star result this wiring test needs. The
        // seven-badge mapping is proven directly on `RaceEvents`.
        model.startRace()
        #expect(model.raceSession.track?.id == .snowTown)
        #expect(model.raceSession.carID == .polarBear)
        model.raceSession.phase = .finished

        let result = model.finishRace()

        #expect(result?.stars == 1)
        #expect(result?.recorded == true)
        #expect(service.pendingAchievements == [.firstRace, .snowDay, .snowplowRider])

        await service.flushPending()

        #expect(backend.reported == [.firstRace, .snowDay, .snowplowRider])
        #expect(backend.submitted == [1])
        #expect(model.save.profiles[0]?.bestStars == 1)
    }

    @Test func aSecondRaceIsNotAFirstRace() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let backend = FakeGameCenterBackend(isAuthenticated: true)
        let service = GameCenterService(backend: backend, defaults: defaults)

        let profile = makeProfile(
            stars: 1,
            car: .bear,
            track: .sunnyTown,
            trophySeen: true
        )
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let model = AppModel(
            store: store,
            storeService: FakeStoreService(entitlement: .free),
            gameCenter: service
        )
        model.selectProfile(slot: 0)

        model.startRace()
        model.raceSession.phase = .finished

        _ = model.finishRace()

        #expect(service.pendingAchievements.isEmpty)
        #expect(backend.reported.isEmpty)

        // The best-stars score is still submitted after every recorded result.
        await service.flushPending()
        #expect(backend.submitted == [1])
    }

    // MARK: - Settings entry and purchase trophy

    @Test func signedOutSettingsTapPresentsTheStoredSignInController() throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let backend = FakeGameCenterBackend(isAuthenticated: false)
        let controller = UIViewController()
        backend.signInController = controller
        var presented: [UIViewController] = []
        let service = GameCenterService(
            backend: backend,
            defaults: defaults,
            present: { presented.append($0) }
        )
        let model = AppModel(
            store: InMemorySaveStore(),
            storeService: FakeStoreService(entitlement: .free),
            gameCenter: service
        )

        // The tap is synchronous: GameKit's controller is presented without
        // waiting on `authenticate()` to finish.
        model.openGameCenter()

        #expect(presented.count == 1)
        #expect(presented.first === controller)
        #expect(model.showGameCenter == false)
    }

    @Test func signedOutSettingsTapOpensTheDashboardWhenNoControllerIsReady() {
        let backend = FakeGameCenterBackend(isAuthenticated: false)
        let service = GameCenterService(backend: backend)
        let model = AppModel(
            store: InMemorySaveStore(),
            storeService: FakeStoreService(entitlement: .free),
            gameCenter: service
        )

        model.openGameCenter()

        #expect(model.showGameCenter)
    }

    @Test func aTrophySurfacedByPurchaseReportsTrophyOnce() async throws {
        let suite = "zoomtown.tests.gamecenter.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        // Signed out: the purchase-trophy badge must queue like any other.
        let backend = FakeGameCenterBackend(isAuthenticated: false)
        let service = GameCenterService(backend: backend, defaults: defaults)
        let profile = makeProfile(stars: 3, trophySeen: false)
        let store = InMemorySaveStore(raw: try save(profile).encoded())
        let storeService = FakeStoreService(entitlement: .free)
        storeService.purchaseResult = .full
        let model = AppModel(
            store: store,
            storeService: storeService,
            gameCenter: service
        )
        model.selectProfile(slot: 0)
        #expect(model.pendingTrophy == false)

        await model.purchaseFullGame()

        #expect(model.pendingTrophy)
        #expect(model.save.profiles[0]?.trophySeen == true)
        #expect(service.pendingAchievements == [.trophy])

        backend.isAuthenticated = true
        await service.authenticate()
        #expect(backend.reported == [.trophy])

        // Surfacing again after the sheet closes must not report twice.
        model.dismissPendingTrophy()
        model.applyEntitlement(.full)
        await service.flushPending()
        #expect(backend.reported == [.trophy])
        #expect(service.pendingAchievements.isEmpty)
    }

    // MARK: - Helpers

    private func save(_ profile: Profile) -> SaveData {
        SaveData(profiles: [profile, nil, nil], settings: .default)
    }

    private func makeProfile(
        stars: Int = 0,
        car: CarID = .bear,
        track: TrackID = .sunnyTown,
        tutorialSeen: Bool = true,
        trophySeen: Bool = false
    ) -> Profile {
        Profile(
            avatar: .star,
            bestStars: stars,
            selectedCar: car,
            selectedTrack: track,
            tutorialSeen: tutorialSeen,
            trophySeen: trophySeen,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
    }
}

enum FakeGameCenterError: Error, Equatable {
    case offline
}

/// A deterministic Game Center backend. It can sign in and out so the queue,
/// the score and the no-account path are all proven without GameKit.
@MainActor
final class FakeGameCenterBackend: GameCenterBackend {
    var isAuthenticated: Bool
    var signInController: UIViewController?
    var reportError: Error?
    var submitError: Error?

    private(set) var authenticateCount = 0
    private(set) var reported: [AchievementID] = []
    private(set) var submitted: [Int] = []

    init(isAuthenticated: Bool) {
        self.isAuthenticated = isAuthenticated
    }

    func authenticate() async {
        authenticateCount += 1
    }

    func report(_ id: AchievementID) async throws {
        if let reportError { throw reportError }
        reported.append(id)
    }

    func submit(bestStars: Int) async throws {
        if let submitError { throw submitError }
        submitted.append(bestStars)
    }
}
