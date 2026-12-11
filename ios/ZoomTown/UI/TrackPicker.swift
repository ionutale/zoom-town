import SwiftUI

/// The circuit strip under the car picker. Every circuit is visible; paid
/// circuits carry a lock and cannot be selected in the free tier. The mini-map
/// is drawn from the real `TrackSpline`, so it always matches the track.
struct TrackPicker: View {
    let model: AppModel

    private var selected: TrackID {
        model.activeProfile?.selectedTrack ?? .sunnyTown
    }

    private var lang: Lang { model.settings.lang }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TrackID.allCases, id: \.self) { id in
                    trackCard(id)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .frame(height: 104)
        .demoScrollAnchor(model.isDemoLaunch)
        .accessibilityIdentifier("garage.tracks")
    }

    private func trackCard(_ id: TrackID) -> some View {
        let unlocked = availableTracks(for: model.entitlement).contains(id)
        let isSelected = selected == id
        return Button {
            Haptics.light()
            model.audio.play(.click)
            if unlocked {
                model.selectTrack(id)
            } else {
                model.showFullGame = true
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(isSelected ? Tokens.white : Tokens.cream.opacity(0.6))
                        .frame(width: 52, height: 52)

                    TrackMiniMap(def: TrackCatalog.def(for: id), color: isSelected ? Tokens.teal : Tokens.inkSoft)
                        .frame(width: 40, height: 40)
                        .opacity(unlocked ? 1 : 0.45)

                    if !unlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Tokens.cream)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Tokens.ink.opacity(0.82)))
                    }
                }

                Text(id.displayName(lang))
                    .font(Theme.Typography.heading(10))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 7)
            .frame(width: 78)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Tokens.cream.opacity(isSelected ? 0.98 : 0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? Tokens.teal : .clear, lineWidth: 3)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("garage.track.\(id.rawValue)")
        .accessibilityLabel(id.displayName(lang))
        .accessibilityValue(
            unlocked
                ? (isSelected
                    ? L10n.key(.selected, lang: lang)
                    : L10n.key(.notSelected, lang: lang))
                : L10n.key(.locked, lang: lang)
        )
        .accessibilityHint(
            unlocked ? "" : L10n.key(.a11yOpensFullGame, lang: lang)
        )
    }
}

/// Draws the circuit outline and the start dot from spline samples.
struct TrackMiniMap: View {
    let def: TrackDef
    var color: Color = Tokens.inkSoft

    var body: some View {
        Canvas { context, size in
            let points = (0..<TrackMiniMap.samples).map { index in
                def.spline.sample(at: Float(index) / Float(TrackMiniMap.samples)).position
            }
            guard let first = points.first else { return }

            let minX = points.map(\.x).min() ?? first.x
            let maxX = points.map(\.x).max() ?? first.x
            let minZ = points.map(\.z).min() ?? first.z
            let maxZ = points.map(\.z).max() ?? first.z
            let spanX = max(maxX - minX, 0.001)
            let spanZ = max(maxZ - minZ, 0.001)
            let padding: CGFloat = 3
            let scale = min(
                (size.width - padding * 2) / CGFloat(spanX),
                (size.height - padding * 2) / CGFloat(spanZ)
            )
            let offsetX = (size.width - CGFloat(spanX) * scale) / 2
            let offsetY = (size.height - CGFloat(spanZ) * scale) / 2

            func point(_ position: SIMD3<Float>) -> CGPoint {
                CGPoint(
                    x: offsetX + CGFloat(position.x - minX) * scale,
                    y: offsetY + CGFloat(position.z - minZ) * scale
                )
            }

            var path = Path()
            path.move(to: point(first))
            for position in points.dropFirst() {
                path.addLine(to: point(position))
            }
            path.closeSubpath()

            context.stroke(
                path,
                with: .color(color),
                style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round)
            )

            let start = point(first)
            let dot = Path(ellipseIn: CGRect(
                x: start.x - 3,
                y: start.y - 3,
                width: 6,
                height: 6
            ))
            context.fill(dot, with: .color(Tokens.gold))
            context.stroke(dot, with: .color(Tokens.ink), lineWidth: 1.2)
        }
        .accessibilityHidden(true)
    }

    private static let samples = 72
}

extension TrackID {
    func displayName(_ lang: Lang) -> String {
        L10n.trackName(self, lang: lang)
    }
}
