import RealityKit
import UIKit
import simd

/// The two celebration effects from `src/lib/game/effects.ts`: a balloon pop
/// (seven sparks and one expanding ring) and a confetti burst (eighteen
/// sparks). Everything is pooled up front and only enabled while alive, so a
/// race never allocates a new mesh for a pickup. Render-only: no simulation or
/// session state reads this class.
@MainActor
final class EffectsScene {
    let root = Entity()

    private final class Spark {
        let entity: ModelEntity
        var velocity = SIMD3<Float>.zero
        var life: Float = 0
        var maxLife: Float = 1
        var spin: Float = 0
        var active = false

        init(entity: ModelEntity) {
            self.entity = entity
        }
    }

    private final class Ring {
        let entity: ModelEntity
        var life: Float = 0
        var maxLife: Float = 0.38
        var active = false

        init(entity: ModelEntity) {
            self.entity = entity
        }
    }

    private let sparkMesh = MeshResource.generateSphere(radius: 0.07)
    private let ringMesh = EffectsScene.makePopRing()
    private let sparks: [Spark]
    private let rings: [Ring]
    private let reducedMotion: Bool
    private var nextSpark = 0
    private var nextRing = 0

    var activeParticles: Int { sparks.reduce(0) { $0 + ($1.active ? 1 : 0) } }
    var activeRings: Int { rings.reduce(0) { $0 + ($1.active ? 1 : 0) } }

    init(
        poolSize: Int = 64,
        ringPoolSize: Int = 4,
        reducedMotion: Bool = false
    ) {
        self.reducedMotion = reducedMotion
        root.name = "Effects"

        var sparkPool: [Spark] = []
        for _ in 0..<max(1, poolSize) {
            let entity = ModelEntity(
                mesh: sparkMesh,
                materials: [UnlitMaterial(color: .white)]
            )
            entity.isEnabled = false
            root.addChild(entity)
            sparkPool.append(Spark(entity: entity))
        }
        sparks = sparkPool

        var ringPool: [Ring] = []
        for _ in 0..<max(1, ringPoolSize) {
            let entity = ModelEntity(
                mesh: ringMesh,
                materials: [UnlitMaterial(color: .white)]
            )
            entity.isEnabled = false
            entity.orientation = simd_quatf(angle: 0, axis: [0, 1, 0])
            root.addChild(entity)
            ringPool.append(Ring(entity: entity))
        }
        rings = ringPool
    }

    /// A balloon pop: one white/gold ring and seven sparks in the balloon's
    /// colour alternating with gold. Calm mode keeps the ring as functional
    /// pickup feedback but skips the travelling sparks.
    func pop(position: SIMD3<Float>, color: SIMD4<Float>) {
        spawnRing(at: position)
        guard !reducedMotion else { return }
        for index in 0..<7 {
            let angle = Float(index) / 7 * 2 * .pi + .random(in: 0...0.4)
            spawnSpark(
                at: position,
                velocity: [
                    cos(angle) * 1.7,
                    1.2 + .random(in: 0...1),
                    sin(angle) * 1.7
                ],
                life: 0.55 + .random(in: 0...0.2),
                spin: .random(in: -4.5...4.5),
                color: index % 2 == 0 ? color : RenderPalette.gold
            )
        }
    }

    /// The finish-line and trophy confetti cannon: eighteen sparks in gold,
    /// pink, teal and cream. Reduced motion removes it entirely rather than
    /// sending particles across the screen.
    func confettiBurst(position: SIMD3<Float>) {
        guard !reducedMotion else { return }
        let colors = [
            RenderPalette.gold,
            RenderPalette.pink,
            RenderPalette.teal,
            RenderPalette.cream
        ]
        for index in 0..<18 {
            let angle = Float(index) / 18 * 2 * .pi
            spawnSpark(
                at: position + SIMD3<Float>(0, 1, 0),
                velocity: [
                    cos(angle) * 3,
                    3 + .random(in: 0...2.5),
                    sin(angle) * 3
                ],
                life: 0.9 + .random(in: 0...0.4),
                spin: .random(in: -6...6),
                color: colors[index % colors.count]
            )
        }
    }

    func update(delta: Float) {
        guard delta.isFinite, delta > 0 else { return }

        for spark in sparks where spark.active {
            spark.life += delta
            spark.velocity.y -= 5.5 * delta
            spark.entity.position += spark.velocity * delta
            spark.entity.orientation = simd_quatf(angle: spark.life * spark.spin, axis: [1, 0, 0])
                * simd_quatf(angle: spark.life * spark.spin * 0.7, axis: [0, 0, 1])
            let progress = spark.life / spark.maxLife
            let scale = max(0.01, 1 - progress)
            spark.entity.scale = SIMD3<Float>(repeating: scale)
            if spark.life >= spark.maxLife {
                spark.active = false
                spark.entity.isEnabled = false
            }
        }

        for ring in rings where ring.active {
            ring.life += delta
            let progress = ring.life / ring.maxLife
            ring.entity.scale = SIMD3<Float>(repeating: 1 + progress * 3.2)
            if ring.life >= ring.maxLife {
                ring.active = false
                ring.entity.isEnabled = false
            }
        }
    }

    private func spawnSpark(
        at position: SIMD3<Float>,
        velocity: SIMD3<Float>,
        life: Float,
        spin: Float,
        color: SIMD4<Float>
    ) {
        let spark = sparks[nextSpark]
        nextSpark = (nextSpark + 1) % sparks.count

        spark.entity.position = position
        spark.entity.scale = SIMD3<Float>(repeating: 1)
        spark.entity.orientation = .init(angle: 0, axis: [0, 1, 0])
        if var model = spark.entity.components[ModelComponent.self] {
            model.materials = [UnlitMaterial(color: color.uiColor)]
            spark.entity.components[ModelComponent.self] = model
        }
        spark.entity.isEnabled = true
        spark.velocity = velocity
        spark.life = 0
        spark.maxLife = life
        spark.spin = spin
        spark.active = true
    }

    private func spawnRing(at position: SIMD3<Float>) {
        let ring = rings[nextRing]
        nextRing = (nextRing + 1) % rings.count

        ring.entity.position = position
        ring.entity.scale = SIMD3<Float>(repeating: 1)
        ring.entity.isEnabled = true
        ring.life = 0
        ring.maxLife = 0.38
        ring.active = true
    }

    /// A flat white annulus lying on the XZ plane, matching the web's
    /// `RingGeometry(0.28, 0.38, 20)`. Quads are wound counter-clockwise when
    /// seen from +Y so the ring's front face points at the chase camera. The
    /// disc fallback keeps the pop visible if mesh generation ever fails.
    static func popRingPart(
        inner: Float = 0.28,
        outer: Float = 0.38,
        segments: Int = 20
    ) -> MeshPart {
        let count = max(3, segments)
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for index in 0..<count {
            let start = Float(index) / Float(count) * 2 * .pi
            let end = Float(index + 1) / Float(count) * 2 * .pi
            let base = UInt32(positions.count)
            positions.append(contentsOf: [
                [cos(start) * inner, 0, sin(start) * inner],
                [cos(start) * outer, 0, sin(start) * outer],
                [cos(end) * outer, 0, sin(end) * outer],
                [cos(end) * inner, 0, sin(end) * inner]
            ])
            normals.append(contentsOf: [
                [0, 1, 0], [0, 1, 0], [0, 1, 0], [0, 1, 0]
            ])
            // inner(start), outer(end), outer(start) is +Y. The old
            // inner/outer/outer order produced a downward-facing ring that
            // RealityKit culled from above.
            indices.append(contentsOf: [
                base, base + 2, base + 1,
                base, base + 3, base + 2
            ])
        }

        return MeshPart(
            positions: positions,
            normals: normals,
            indices: indices,
            color: RenderPalette.white
        )
    }

    private static func makePopRing() -> MeshResource {
        let part = popRingPart()
        var descriptor = MeshDescriptor(name: "PopRing")
        descriptor.positions = MeshBuffers.Positions(part.positions)
        descriptor.normals = MeshBuffers.Normals(part.normals)
        descriptor.primitives = .triangles(part.indices)

        do {
            return try MeshResource.generate(from: [descriptor])
        } catch {
            return MeshResource.generateCylinder(height: 0.02, radius: 0.35)
        }
    }
}
