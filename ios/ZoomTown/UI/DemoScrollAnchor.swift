import SwiftUI

/// A DEBUG-only initial scroll position for the demo screenshot surfaces.
/// The real garage keeps its leading anchor; a seeded Snow Town run starts at
/// the trailing end so the paid car and circuit are visible without a swipe.
private struct DemoScrollAnchor: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        #if DEBUG
        content.defaultScrollAnchor(active ? .trailing : .leading)
        #else
        content
        #endif
    }
}

extension View {
    func demoScrollAnchor(_ active: Bool) -> some View {
        modifier(DemoScrollAnchor(active: active))
    }
}
