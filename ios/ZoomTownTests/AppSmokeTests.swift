import Testing
@testable import ZoomTown

@Test @MainActor func appModelStartsAtProfiles() {
    let model = AppModel()
    #expect(model.route == .profiles)
}
