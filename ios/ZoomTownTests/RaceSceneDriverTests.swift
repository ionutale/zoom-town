import Testing
@testable import ZoomTown

/// A race view that disappears and reappears cancels its frame subscription on
/// the way out. The driver keeps the factory and must re-subscribe on the way
/// back instead of freezing on the road.
@Suite @MainActor struct RaceSceneDriverTests {
    @Test func driverResubscribesAfterStop() {
        let driver = RaceSceneDriver()
        var created = 0
        var cancelled = 0

        driver.startSubscribing { _ in
            created += 1
            return { cancelled += 1 }
        }
        #expect(driver.isSubscribed)
        #expect(created == 1)

        driver.stop()
        #expect(!driver.isSubscribed)
        #expect(cancelled == 1)

        driver.resume()
        #expect(driver.isSubscribed)
        #expect(created == 2)

        // A second appear while already subscribed is a no-op.
        driver.resume()
        #expect(created == 2)

        driver.stop()
        #expect(cancelled == 2)
    }

    @Test func resumingBeforeTheSceneExistsDoesNothing() {
        let driver = RaceSceneDriver()

        driver.resume()

        #expect(!driver.isSubscribed)
    }
}
