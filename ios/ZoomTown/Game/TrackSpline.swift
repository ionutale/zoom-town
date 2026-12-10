import simd

/// One source control point on a circuit, in the same XZ plane as the web track.
struct TrackControlPoint: Sendable {
    let x: Float
    let z: Float
}

struct TrackSample: Sendable {
    let position: SIMD3<Float>
    let tangent: SIMD3<Float>
    let normal: SIMD3<Float>
    let progress: Float
}

struct TrackProjection: Sendable {
    let progress: Float
    let lateral: Float
}

/// A closed Catmull-Rom circuit, ported from the web's `Track` class
/// (`src/lib/game/track.ts`): closed, `catmullrom` curve type, tension 0.5,
/// 2400 arc-length divisions and 720 projection samples.
struct TrackSpline: Sendable {
    /// Number of cached centreline samples used by `project(_:)`.
    static let sampleCount = 720

    /// Matches the web's `curve.arcLengthDivisions`.
    private static let arcLengthDivisions = 2400

    let length: Float
    let width: Float

    private let points: [SIMD2<Double>]
    private let arcLengths: [Double]
    private let arcLength: Double
    private let coarse: [SIMD2<Float>]

    init(controlPoints: [TrackControlPoint], width: Float = TrackTuning.width) {
        precondition(
            controlPoints.count >= 4,
            "A closed Catmull-Rom spline needs at least four control points"
        )
        let points = controlPoints.map { SIMD2<Double>(Double($0.x), Double($0.z)) }
        self.points = points
        self.width = width

        var lengths = [Double](repeating: 0, count: Self.arcLengthDivisions + 1)
        var total = 0.0
        var previous = Self.curvePoint(points, at: 0)
        for index in 1...Self.arcLengthDivisions {
            let u = Double(index) / Double(Self.arcLengthDivisions)
            let current = Self.curvePoint(points, at: u)
            total += simd_distance(previous, current)
            lengths[index] = total
            previous = current
        }
        self.arcLengths = lengths
        self.arcLength = total
        self.length = Float(total)

        self.coarse = (0..<Self.sampleCount).map { index in
            let progress = Double(index) / Double(Self.sampleCount)
            let point = Self.curvePoint(
                points,
                at: Self.uniformT(
                    for: progress * total,
                    arcLengths: lengths,
                    total: total
                )
            )
            return SIMD2<Float>(Float(point.x), Float(point.y))
        }
    }

    /// Wraps progress into `0..<1` so a lap counts once per crossing.
    static func wrap(_ progress: Float) -> Float {
        guard progress.isFinite else { return 0 }
        let wrapped = progress - progress.rounded(.down)
        return wrapped >= 1 ? 0 : wrapped
    }

    func sample(at t: Float) -> TrackSample {
        let progress = Self.wrap(t)
        let u = Self.uniformT(
            for: Double(progress) * arcLength,
            arcLengths: arcLengths,
            total: arcLength
        )
        let point = Self.curvePoint(points, at: u)
        let derivative = Self.curveDerivative(points, at: u)
        let speed = simd_length(derivative)
        let direction = speed > 1e-9 ? derivative / speed : SIMD2<Double>(1, 0)
        let tangent = SIMD3<Float>(Float(direction.x), 0, Float(direction.y))
        let normal = SIMD3<Float>(-tangent.z, 0, tangent.x)
        return TrackSample(
            position: SIMD3<Float>(Float(point.x), 0, Float(point.y)),
            tangent: tangent,
            normal: normal,
            progress: progress
        )
    }

    /// Returns the arc-length progress and signed lateral offset of `position`.
    /// Lateral is measured along the web's right-hand normal, `(-tangent.z, 0, tangent.x)`.
    func project(_ position: SIMD3<Float>) -> TrackProjection {
        let point = SIMD2<Float>(position.x, position.z)
        let count = coarse.count

        var nearestIndex = 0
        var nearestDistance = Float.greatestFiniteMagnitude
        for (index, candidate) in coarse.enumerated() {
            let distance = simd_length_squared(point - candidate)
            if distance < nearestDistance {
                nearestDistance = distance
                nearestIndex = index
            }
        }

        var bestSegment = nearestIndex
        var bestFraction: Float = 0
        var bestDistance = Float.greatestFiniteMagnitude
        for offset in -2...2 {
            let segment = (nearestIndex + offset + count) % count
            let start = coarse[segment]
            let end = coarse[(segment + 1) % count]
            let span = end - start
            let denominator = simd_length_squared(span)
            let fraction = denominator > 0
                ? min(max(simd_dot(point - start, span) / denominator, 0), 1)
                : 0
            let closest = start + span * fraction
            let distance = simd_length_squared(point - closest)
            if distance < bestDistance {
                bestDistance = distance
                bestSegment = segment
                bestFraction = fraction
            }
        }

        let progress = Self.wrap((Float(bestSegment) + bestFraction) / Float(count))
        let frame = sample(at: progress)
        let start = coarse[bestSegment]
        let end = coarse[(bestSegment + 1) % count]
        let closest = start + (end - start) * bestFraction
        let lateral = simd_dot(
            point - closest,
            SIMD2<Float>(frame.normal.x, frame.normal.z)
        )
        return TrackProjection(progress: progress, lateral: lateral)
    }

    /// Clamps a lateral offset to half the track width, keeping the car on the road.
    func clamp(_ lateral: Float) -> Float {
        min(max(lateral, -width / 2), width / 2)
    }

    // MARK: - Catmull-Rom maths (matches three.js `CatmullRomCurve3`)

    private static func curvePoint(_ points: [SIMD2<Double>], at u: Double) -> SIMD2<Double> {
        let count = points.count
        let scaled = u * Double(count)
        var index = Int(scaled.rounded(.down))
        index = min(max(index, 0), count - 1)
        let weight = scaled - Double(index)
        let p0 = points[(index - 1 + count) % count]
        let p1 = points[index]
        let p2 = points[(index + 1) % count]
        let p3 = points[(index + 2) % count]
        return cubic(p0, p1, p2, p3, weight)
    }

    private static func curveDerivative(
        _ points: [SIMD2<Double>],
        at u: Double
    ) -> SIMD2<Double> {
        let count = points.count
        let scaled = u * Double(count)
        var index = Int(scaled.rounded(.down))
        index = min(max(index, 0), count - 1)
        let weight = scaled - Double(index)
        let p0 = points[(index - 1 + count) % count]
        let p1 = points[index]
        let p2 = points[(index + 1) % count]
        let p3 = points[(index + 2) % count]
        let t0 = (p2 - p0) * 0.5
        let t1 = (p3 - p1) * 0.5
        let c1 = t0
        let c2 = -3 * p1 + 3 * p2 - 2 * t0 - t1
        let c3 = 2 * p1 - 2 * p2 + t0 + t1
        return 3 * c3 * weight * weight + 2 * c2 * weight + c1
    }

    private static func cubic(
        _ p0: SIMD2<Double>,
        _ p1: SIMD2<Double>,
        _ p2: SIMD2<Double>,
        _ p3: SIMD2<Double>,
        _ weight: Double
    ) -> SIMD2<Double> {
        let t0 = (p2 - p0) * 0.5
        let t1 = (p3 - p1) * 0.5
        let c0 = p1
        let c1 = t0
        let c2 = -3 * p1 + 3 * p2 - 2 * t0 - t1
        let c3 = 2 * p1 - 2 * p2 + t0 + t1
        return c0 + (c1 + (c2 + c3 * weight) * weight) * weight
    }

    /// Maps an arc-length distance to the curve's uniform parameter `t`.
    private static func uniformT(
        for target: Double,
        arcLengths: [Double],
        total: Double
    ) -> Double {
        let divisions = arcLengths.count - 1
        guard total > 0, divisions > 0 else { return 0 }
        let clamped = min(max(target, 0), total)

        var low = 0
        var high = divisions
        while low < high {
            let middle = (low + high + 1) / 2
            if arcLengths[middle] <= clamped {
                low = middle
            } else {
                high = middle - 1
            }
        }

        let index = min(low, divisions - 1)
        let span = arcLengths[index + 1] - arcLengths[index]
        let fraction = span > 0 ? (clamped - arcLengths[index]) / span : 0
        return min((Double(index) + fraction) / Double(divisions), 1)
    }
}
