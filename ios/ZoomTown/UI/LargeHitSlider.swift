import SwiftUI
import UIKit

/// A `UISlider` whose accessibility frame is the full row height even though
/// the visible track is thinner. VoiceOver and XCUITest see the same 64 pt
/// activation region the touch handling uses.
private final class ExpandedHitSlider: UISlider {
    private let minimumHitHeight: CGFloat = 64

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let vertical = max(0, (minimumHitHeight - bounds.height) / 2)
        return bounds.insetBy(dx: 0, dy: -vertical).contains(point)
    }

    override var accessibilityFrame: CGRect {
        get {
            var frame = super.accessibilityFrame
            guard frame.height < minimumHitHeight else { return frame }
            let delta = (minimumHitHeight - frame.height) / 2
            frame = frame.insetBy(dx: 0, dy: -delta)
            return frame
        }
        set {
            super.accessibilityFrame = newValue
        }
    }
}

/// A native slider wrapper with a real 64 pt activation region.
///
/// SwiftUI's `Slider` reports a ~31 pt tall control no matter how large its
/// outer frame is. Wrapping the UIKit control and giving the view a 64 pt
/// frame makes the whole row height tappable/draggable while keeping native
/// slider semantics (VoiceOver adjustable, XCUITest `adjust`).
struct LargeHitSlider: UIViewRepresentable {
    @Binding var value: Double
    let identifier: String
    let label: String

    func makeCoordinator() -> Coordinator {
        Coordinator(value: $value)
    }

    func makeUIView(context: Context) -> UISlider {
        let slider = ExpandedHitSlider()
        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.isContinuous = true
        slider.tintColor = UIColor(Tokens.teal)
        slider.accessibilityIdentifier = identifier
        slider.accessibilityLabel = label
        slider.addTarget(
            context.coordinator,
            action: #selector(Coordinator.valueChanged(_:)),
            for: .valueChanged
        )
        return slider
    }

    func updateUIView(_ slider: UISlider, context: Context) {
        let clamped = Float(min(max(value, 0), 1))
        if abs(slider.value - clamped) > 0.0001 {
            slider.value = clamped
        }
        slider.accessibilityIdentifier = identifier
        slider.accessibilityLabel = label
    }

    @MainActor
    final class Coordinator {
        private let value: Binding<Double>

        init(value: Binding<Double>) {
            self.value = value
        }

        @objc func valueChanged(_ sender: UISlider) {
            value.wrappedValue = Double(sender.value)
        }
    }
}
