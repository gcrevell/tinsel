import Foundation

extension Mapping {
    /// How many times the gaps between nearby LEDs a spot can be from both neighbours before it's taken for a
    /// reflection or another light.
    static let strayGap = 5.0
    static let nearbyGaps = 10

    static func droppingStrays(from view: MappingView, wires: [Int]) -> MappingView {
        var pairs: [(Int, Int)] = []
        var start = 0
        for size in wires {
            let found = (start..<start + size).filter { view.spots[$0] != nil }
            pairs += zip(found, found.dropFirst()).map { ($0, $1) }
            start += size
        }
        func step(_ a: Int, _ b: Int) -> Double {
            guard let p = view.spots[a], let q = view.spots[b] else { return 0 }
            return hypot(p.x - q.x, p.y - q.y) / Double(b - a)
        }
        let steps = pairs.map(step)
        var neighbours: [Int: Int] = [:]
        var farNeighbours: [Int: Int] = [:]
        for (k, (a, b)) in pairs.enumerated() {
            let nearby = steps[max(0, k - nearbyGaps)...min(steps.count - 1, k + nearbyGaps)].sorted()
            neighbours[a, default: 0] += 1
            neighbours[b, default: 0] += 1
            if steps[k] > strayGap * nearby[nearby.count / 2] {
                farNeighbours[a, default: 0] += 1
                farNeighbours[b, default: 0] += 1
            }
        }
        var view = view
        for (i, far) in farNeighbours where far == neighbours[i] {
            view.spots[i] = nil
        }
        return view
    }
}
