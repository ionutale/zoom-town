import Foundation
import Testing
import simd
@testable import ZoomTown

/// The chase camera contract from the web `ChaseCamera`: 4.8 m above, 8.5 m
/// behind, 68 degrees of vertical FOV, 71 while boosting and 65 in calm mode.
@Suite struct CameraRigTests {
    @Test func chaseCameraUsesExpectedFov() {
        let rig = CameraRig()
        #expect(rig.transform(car: .neutral, speed: 0, boost: false, calm: false).fov == 68)
        #expect(rig.transform(car: .neutral, speed: 0, boost: true, calm: false).fov == 71)
        #expect(rig.transform(car: .neutral, speed: 0, boost: false, calm: true).fov == 65)
        // Calm wins over boost, exactly like the web camera.
        #expect(rig.transform(car: .neutral, speed: 0, boost: true, calm: true).fov == 65)
    }

    @Test func chaseCameraSitsAboveBehindAndLooksAhead() {
        let track = TrackCatalog.def(for: .sunnyTown)
        let rig = CameraRig(track: track)
        let progress: Float = 0.25
        let frame = track.spline.sample(at: progress)
        let heading = Float(atan2(frame.tangent.x, frame.tangent.z))

        var car = CarState.neutral
        car.progress = progress
        car.heading = heading

        let pose = rig.transform(car: car, speed: 0, boost: false, calm: false)
        #expect(abs(pose.position.y - 4.8) < 0.001)
        #expect(abs(pose.target.y - 1.25) < 0.001)
        #expect(abs(simd_dot(pose.position - frame.position, frame.tangent) + 8.5) < 0.01)
        #expect(abs(simd_dot(pose.target - frame.position, frame.tangent) - 9) < 0.01)
    }

    @Test func calmCameraLooksCloserThanTheRaceCamera() {
        let rig = CameraRig()
        let calm = rig.transform(car: .neutral, speed: 0, boost: false, calm: true)
        let race = rig.transform(car: .neutral, speed: 0, boost: false, calm: false)
        #expect(abs(calm.target.z - 5) < 0.001)
        #expect(abs(race.target.z - 9) < 0.001)
    }

    @Test func yawEaseUsesTheSnappyTimeConstant() {
        // 1 - exp(-1) at the 0.05 s time constant, and no jump on a zero step.
        let alpha = CameraRig.yawEaseAlpha(delta: 0.05)
        #expect(abs(Double(alpha) - (1 - exp(-1))) < 0.0001)
        #expect(CameraRig.yawEaseAlpha(delta: 0) == 0)
    }
}
