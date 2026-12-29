import Foundation
import simd

public struct ClothSettings: Sendable {
    public var columns: Int
    public var rows: Int
    public var spacing: Float
    public var gravity: SIMD3<Float>
    public var damping: Float
    public var stretchStiffness: Float
    public var bendStiffness: Float
    public var wind: SIMD3<Float>
    public var pinTopEdge: Bool

    public init(columns: Int = 32, rows: Int = 32, spacing: Float = 0.035,
                gravity: SIMD3<Float> = SIMD3(0, -9.81, 0), damping: Float = 0.012,
                stretchStiffness: Float = 0.92, bendStiffness: Float = 0.18,
                wind: SIMD3<Float> = SIMD3(0.8, 0, 0.3), pinTopEdge: Bool = true) {
        self.columns = max(2, columns)
        self.rows = max(2, rows)
        self.spacing = max(0.001, spacing)
        self.gravity = gravity
        self.damping = min(0.99, max(0, damping))
        self.stretchStiffness = min(1, max(0, stretchStiffness))
        self.bendStiffness = min(1, max(0, bendStiffness))
        self.wind = wind
        self.pinTopEdge = pinTopEdge
    }
}

public struct ClothSimulation: Sendable {
    public private(set) var positions: [SIMD3<Float>]
    public private(set) var previous: [SIMD3<Float>]
    public let settings: ClothSettings
    private var constraints: [(Int, Int, Float, Float)] = []

    public init(settings: ClothSettings = ClothSettings()) {
        self.settings = settings
        var points: [SIMD3<Float>] = []
        for y in 0..<settings.rows {
            for x in 0..<settings.columns {
                points.append(SIMD3(Float(x) * settings.spacing,
                                    1.5 - Float(y) * settings.spacing,
                                    0))
            }
        }
        positions = points
        previous = points
        buildConstraints()
    }

    private mutating func buildConstraints() {
        for y in 0..<settings.rows {
            for x in 0..<settings.columns {
                let i = y * settings.columns + x
                if x + 1 < settings.columns { constraints.append((i, i + 1, settings.spacing, settings.stretchStiffness)) }
                if y + 1 < settings.rows { constraints.append((i, i + settings.columns, settings.spacing, settings.stretchStiffness)) }
                if x + 2 < settings.columns { constraints.append((i, i + 2, settings.spacing * 2, settings.bendStiffness)) }
                if y + 2 < settings.rows { constraints.append((i, i + settings.columns * 2, settings.spacing * 2, settings.bendStiffness)) }
                if x + 1 < settings.columns && y + 1 < settings.rows {
                    constraints.append((i, i + settings.columns + 1, settings.spacing * 1.41421356, settings.stretchStiffness * 0.7))
                }
            }
        }
    }

    public mutating func step(deltaTime: Float, iterations: Int = 6, floorHeight: Float = 0) {
        let dt = min(1.0 / 20.0, max(1.0 / 300.0, deltaTime))
        let dt2 = dt * dt
        for index in positions.indices {
            if isPinned(index) { continue }
            let current = positions[index]
            let velocity = (current - previous[index]) * (1 - settings.damping)
            previous[index] = current
            let windForce = settings.wind * 0.35
            positions[index] = current + velocity + (settings.gravity + windForce) * dt2
            positions[index].y = max(floorHeight, positions[index].y)
        }

        for _ in 0..<max(1, iterations) {
            for (a, b, rest, stiffness) in constraints {
                if isPinned(a) && isPinned(b) { continue }
                let delta = positions[b] - positions[a]
                let distance = simd_length(delta)
                if distance < 0.000001 { continue }
                let correction = delta * (((distance - rest) / distance) * stiffness)
                if isPinned(a) {
                    positions[b] -= correction
                } else if isPinned(b) {
                    positions[a] += correction
                } else {
                    positions[a] += correction * 0.5
                    positions[b] -= correction * 0.5
                }
            }
            for index in positions.indices where !isPinned(index) {
                positions[index].y = max(floorHeight, positions[index].y)
            }
        }
    }

    public func wrinkleEnergy() -> Float {
        var energy: Float = 0
        for (a, b, rest, _) in constraints {
            let strain = (simd_length(positions[b] - positions[a]) - rest) / max(rest, 0.0001)
            energy += strain * strain
        }
        return energy / Float(max(1, constraints.count))
    }

    private func isPinned(_ index: Int) -> Bool {
        settings.pinTopEdge && index / settings.columns == 0
    }
}
