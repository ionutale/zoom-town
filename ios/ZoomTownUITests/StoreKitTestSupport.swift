import XCTest

/// Shared guard for the live StoreKit tests.
///
/// The iOS 26.4/26.5 simulator runtime cannot load a StoreKit test
/// configuration from an `xcodebuild test` CLI run (`SKInternalErrorDomain
/// Code=3`, FB22237318). The same tests pass on the iOS 18.5 floor, so the
/// known-broken runtime skips with the release evidence pointer instead of
/// failing the whole suite. A non-26.4 runtime still fails hard.
@MainActor
enum StoreKitTestSupport {
    static let skipReason = """
    iOS 26.4/26.5 simulator cannot load the StoreKit test configuration from \
    xcodebuild (SKInternalErrorDomain Code=3, FB22237318). The iOS 18.5 floor \
    runs the live purchase/restore/refund test; the signed-sandbox checklist in \
    AppStore/sandbox-evidence.md covers the current runtime before release.
    """

    static var hasKnownSimulatorRegression: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 26, minorVersion: 4, patchVersion: 0)
        )
    }

    /// Waits without failing the test when the product never arrives.
    static func waitUntilEnabled(
        _ element: XCUIElement,
        timeout: TimeInterval
    ) -> Bool {
        let enabled = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isEnabled == true"),
            object: element
        )
        return XCTWaiter.wait(for: [enabled], timeout: timeout) == .completed
    }
}
