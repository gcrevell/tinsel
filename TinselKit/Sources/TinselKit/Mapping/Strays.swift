import Foundation

extension Mapping {
    /// How many times the gaps between nearby LEDs on its wire a spot can be from both neighbors before it's taken for a
    /// reflection or another light.
    static let strayGap = 5.0
    static let nearbyGaps = 10

    static func droppingStrays(from view: MappingView, wires: [Int]) -> MappingView {
        func step(_ a: Int, _ b: Int) -> Double {
            guard let p = view.spots[a], let q = view.spots[b] else { return 0 }
            return hypot(p.x - q.x, p.y - q.y) / Double(b - a)
        }
        var neighbors: [Int: Int] = [:]
        var farNeighbors: [Int: Int] = [:]
        var start = 0
        for size in wires {
            let found = (start..<start + size).filter { view.spots[$0] != nil }
            start += size
            let pairs = Array(zip(found, found.dropFirst()))
            let steps = pairs.map(step)
            for (k, (a, b)) in pairs.enumerated() {
                let nearby = steps[max(0, k - nearbyGaps)...min(steps.count - 1, k + nearbyGaps)].sorted()
                neighbors[a, default: 0] += 1
                neighbors[b, default: 0] += 1
                if steps[k] > strayGap * nearby[nearby.count / 2] {
                    farNeighbors[a, default: 0] += 1
                    farNeighbors[b, default: 0] += 1
                }
            }
        }
        var view = view
        for (i, far) in farNeighbors where far == neighbors[i] {
            view.spots[i] = nil
        }
        return view
    }
}
