import Testing
@testable import ZoomTown

@Test @MainActor func appModelStartsAtProfiles() {
    let model = AppModel(
        store: InMemorySaveStore(),
        storeService: FakeStoreService(entitlement: .free)
    )
    #expect(model.route == .profiles)
}
