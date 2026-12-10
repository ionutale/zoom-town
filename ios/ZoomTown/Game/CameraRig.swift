import Foundation
import simd

/// The chase camera from the web `ChaseCamera` (`src/lib/game/camera.ts`).
///
/// The rig is a pure pose calculator: it turns a car pose into the camera's
/// world position, look target and vertical field of view. It keeps no
/// smoothing state, because a value-type `transform` is easy to test; the race
/// view eases the yaw with `yawEaseAlpha(delta:)`, matching the web's 0.18 s
/// position time constant.
struct CameraRig: Sendable {
    /// Height of the lens above the car, in metres.
    static let height: Float = 4.8
    /// Horizontal distance behind the car, in metres.
    static let distance: Float = 8.5
    /// How far up the road the camera looks while racing.
    static let lookAhead: Float = 9
    /// Calm mode looks closer, like the web's reduced-motion camera.
    static let calmLookAhead: Float = 5
    /// Height of the look target above the road.
    static let lookHeight: Float = 1.25

    static let baseFOV: Float = 68
    static let boostFOV: Float = 71
    static let calmFOV: Float = 65

    /// The web eases the camera with `1 - exp(-5.5 * dt)`, a 0.18 s time
    /// constant. The same constant keeps the native camera's yaw smooth.
    static let yawEaseSeconds: Float = 0.18

    /// The circuit the car is racing on. Without one the rig anchors at the
    /// origin, which is all a pure FOV or offset test needs.
    let track: TrackDef?

    init(track: TrackDef? = nil) {
        self.track = track
    }

    /// The camera pose for `car`. `speed` is accepted for a future speed-based
    /// pull-back; the web v1 camera does not use it.
    func transform(
        car: CarState,
        speed: Float,
        boost: Bool,
        calm: Bool
    ) -> (position: SIMD3<Float>, target: SIMD3<Float>, fov: Float) {
        let anchor = worldPosition(of: car)
        let forward = SIMD3<Float>(
            Float(sin(Double(car.heading))),
            0,
            Float(cos(Double(car.heading)))
        )
        let ahead = calm ? Self.calmLookAhead : Self.lookAhead
        let position = anchor
            - forward * Self.distance
            + SIMD3<Float>(0, Self.height, 0)
        let target = anchor
            + forward * ahead
            + SIMD3<Float>(0, Self.lookHeight, 0)

        // Calm wins over boost, exactly like the web camera.
        let fov: Float = boost && !calm
            ? Self.boostFOV
            : (calm ? Self.calmFOV : Self.baseFOV)
        return (position, target, fov)
    }

    /// The exponential easing step for one frame. A non-positive or non-finite
    /// delta is a no-op so the first frame cannot snap the yaw.
    static func yawEaseAlpha(delta: Float) -> Float {
        guard delta.isFinite, delta > 0 else { return 0 }
        return 1 - exp(-delta / Self.yawEaseSeconds)
    }

    /// Wraps an angle into `-pi...pi`, so the yaw ease always takes the short
    /// way around the circle.
    static func shortestAngle(_ angle: Float) -> Float {
        Float(atan2(sin(Double(angle)), cos(Double(angle))))
    }

    private func worldPosition(of car: CarState) -> SIMD3<Float> {
        guard let track else { return .zero }
        let frame = track.spline.sample(at: car.progress)
        return frame.position + frame.normal * car.lateral
    }
}
