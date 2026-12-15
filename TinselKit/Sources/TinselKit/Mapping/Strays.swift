import Foundation

extension Mapping {
    /// How many times the gaps between nearby LEDs a spot can be from both neighbors before it's taken for a
    /// reflection or another light.
    static let strayGap = 5.0
    static let nearbyGaps = 10
    /// LEDs on a wire are never farther apart than the wire between them, so in space a stray stands out sooner.
    static let strayGapInSpace = 3.0

    static func droppingStrays(from view: MappingView, wires: [Int]) -> MappingView {
        var view = view
        let places = droppingStrays(from: view.spots.map { $0.map { SIMD2($0.x, $0.y) } }, wires: wires)
        view.spots = zip(view.spots, places).map { spot, place in place == nil ? nil : spot }
        return view
    }

    /// `places` without any far from both their neighbors along the wire, as a reflection or another light would be.
    /// `wires` is each light's LED count, in group order.
    static func droppingStrays<Place: SIMD>(
        from places: [Place?], wires: [Int], gap: Double = strayGap
    ) -> [Place?] where Place.Scalar == Double {
        var pairs: [(Int, Int)] = []
        var start = 0
        for size in wires {
            let found = (start..<start + size).filter { places[$0] != nil }
            pairs += zip(found, found.dropFirst()).map { ($0, $1) }
            start += size
        }
        func step(_ a: Int, _ b: Int) -> Double {
            guard let p = places[a], let q = places[b] else { return 0 }
            return ((p - q) * (p - q)).sum().squareRoot() / Double(b - a)
        }
        let steps = pairs.map(step)
        var neighbors: [Int: Int] = [:]
        var farNeighbors: [Int: Int] = [:]
        for (k, (a, b)) in pairs.enumerated() {
            let nearby = steps[max(0, k - nearbyGaps)...min(steps.count - 1, k + nearbyGaps)].sorted()
            neighbors[a, default: 0] += 1
            neighbors[b, default: 0] += 1
            if steps[k] > gap * nearby[nearby.count / 2] {
                farNeighbors[a, default: 0] += 1
                farNeighbors[b, default: 0] += 1
            }
        }
        var places = places
        for (i, far) in farNeighbors where far == neighbors[i] {
            places[i] = nil
        }
        return places
    }
}
