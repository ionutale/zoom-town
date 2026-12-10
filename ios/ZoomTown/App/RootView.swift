import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        switch model.route {
        case .profiles:
            ProfilesPlaceholder()
        case .garage:
            RoutePlaceholder(title: "Garage")
        case .race:
            RealitySceneView(track: TrackCatalog.def(for: .sunnyTown), car: .bear)
        case .settings:
            RoutePlaceholder(title: "Settings")
        }
    }
}

// Temporary stand-in for the profile picker. It carries the launch title and
// the UI test identifier until Task 4 replaces it with the real screen.
private struct ProfilesPlaceholder: View {
    var body: some View {
        ZStack {
            Theme.skyGradient
                .ignoresSafeArea()

            Text("Zoom Town")
                .font(Theme.Typography.title(56))
                .foregroundStyle(Theme.Colors.primaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.Layout.spacing)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("ZoomTown.Title")
        }
    }
}

private struct RoutePlaceholder: View {
    let title: String

    var body: some View {
        ZStack {
            Theme.skyGradient
                .ignoresSafeArea()

            Text(title)
                .font(Theme.Typography.heading(32))
                .foregroundStyle(Theme.Colors.primaryText)
        }
    }
}
