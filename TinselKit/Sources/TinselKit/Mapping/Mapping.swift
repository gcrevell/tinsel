import Foundation

/// Where one LED showed up in a photo, in image heights from the top left, and how much brighter it made that spot.
public struct Spot: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var strength: Double

    public init(x: Double, y: Double, strength: Double = 1) {
        self.x = x
        self.y = y
        self.strength = strength
    }
}

/// The side of the tree a photo was taken from, walking around it to the right.
public enum Side: Int, Sendable, CaseIterable {
    case front = 0, right = 90, back = 180, left = 270

    var name: String { "\(self)" }
}

public struct MappingView: Sendable {
    public var side: Side
    /// The guide line the trunk was lined up with, in image heights from the left.
    public var center: Double
    /// One for each LED in the group, nil where it wasn't found.
    public var spots: [Spot?]

    public init(side: Side, center: Double, spots: [Spot?]) {
        self.side = side
        self.center = center
        self.spots = spots
    }
}

public enum Mapping {
    /// The group's layout: x and z from -1 to 1, y from 0 at the lowest LED to 1 at the highest. `wires` is each
    /// light's LED count, in group order. An LED no photo found, or found far from both its neighbors, goes between
    /// its neighbors on the same wire.
    public static func layout(from views: [MappingView], wires: [Int]) throws -> [Layout.Point] {
        let count = wires.reduce(0, +)
        guard Set(views.map(\.side)).count >= 2 else { throw LightError("Map at least two sides of the tree") }
        for view in views where view.spots.count != count {
            throw LightError("The \(view.side.name) photos have \(view.spots.count) LEDs, not the group's \(count)")
        }
        var heights = [[Estimate]](repeating: [], count: count)
        var xs = heights, zs = heights
        for view in views.map({ droppingStrays(from: $0, wires: wires) }) {
            let (scale, offset) = try heightFit(of: view, to: heights.map(average))
            let acrossFrontAndBack = view.side == .front || view.side == .back
            let sign: Double = view.side == .front || view.side == .left ? 1 : -1
            var across = view.spots.map { $0.map { sign * scale * ($0.x - view.center) } }
            let earlier = (acrossFrontAndBack ? xs : zs).map(average)
            let shifts = zip(earlier, across).compactMap { old, new in old.flatMap { old in new.map { old - $0 } } }
            if shifts.count >= 3 {
                let shift = shifts.sorted()[shifts.count / 2]
                across = across.map { $0.map { $0 + shift } }
            }
            for (i, spot) in view.spots.enumerated() {
                guard let spot, let value = across[i] else { continue }
                heights[i].append(Estimate(value: offset - scale * spot.y, weight: spot.strength))
                if acrossFrontAndBack {
                    xs[i].append(Estimate(value: value, weight: spot.strength))
                } else {
                    zs[i].append(Estimate(value: value, weight: spot.strength))
                }
            }
        }
        let y = try filled(heights.map(average), wires: wires, from: "any side")
        let x = try filled(xs.map(average), wires: wires, from: "the front or back")
        let z = try filled(zs.map(average), wires: wires, from: "the left or right")
        return zip(zip(normalized(x, -1, 1), normalized(y, 0, 1)), normalized(z, -1, 1)).map {
            Layout.Point(x: $0.0, y: $0.1, z: $1)
        }
    }

    /// The side that saw each LED most clearly, leaving out strays as `layout` does, or nil where no side saw it.
    public static func clearestSides(of views: [MappingView], wires: [Int]) -> [Side?] {
        let views = views.map { droppingStrays(from: $0, wires: wires) }
        return (0..<wires.reduce(0, +)).map { led in
            views.compactMap { view in view.spots[led].map { (side: view.side, strength: $0.strength) } }
                .max { $0.strength < $1.strength }?.side
        }
    }

    /// The scale and offset that best line this view's heights up with those found from earlier views.
    private static func heightFit(of view: MappingView, to earlier: [Double?]) throws -> (Double, Double) {
        guard earlier.contains(where: { $0 != nil }) else { return (1, 0) }
        let pairs = zip(view.spots, earlier).compactMap { spot, height in
            spot.flatMap { spot in height.map { (seen: -spot.y, known: $0, weight: spot.strength) } }
        }
        guard pairs.count >= 3 else {
            throw LightError(
                "The \(view.side.name) photos found only \(pairs.count) of the LEDs found from other sides. "
                    + "Map that side again with the whole tree in view.")
        }
        let total = pairs.reduce(0) { $0 + $1.weight }
        let meanSeen = pairs.reduce(0) { $0 + $1.seen * $1.weight } / total
        let meanKnown = pairs.reduce(0) { $0 + $1.known * $1.weight } / total
        let covariance = pairs.reduce(0) { $0 + $1.weight * ($1.seen - meanSeen) * ($1.known - meanKnown) }
        let variance = pairs.reduce(0) { $0 + $1.weight * ($1.seen - meanSeen) * ($1.seen - meanSeen) }
        let scale = covariance / variance
        guard scale.isFinite, scale > 0 else {
            throw LightError(
                "The \(view.side.name) photos don't line up with the others. "
                    + "Map that side again, holding the camera at the same height.")
        }
        return (scale, meanKnown - scale * meanSeen)
    }

    private static func filled(_ values: [Double?], wires: [Int], from sides: String) throws -> [Double] {
        var start = 0
        return try wires.enumerated().flatMap { n, size in
            let wire = Array(values[start..<start + size])
            start += size
            let known = wire.indices.filter { wire[$0] != nil }
            guard let first = known.first, let last = known.last else {
                throw LightError(
                    "No LEDs on light \(n + 1) of \(wires.count) were found from \(sides). "
                        + "Map again in a darker room, with the whole light in view.")
            }
            var out = wire.map { $0 ?? 0 }
            for i in 0..<first { out[i] = out[first] }
            for i in last..<size { out[i] = out[last] }
            for (a, b) in zip(known, known.dropFirst()) where b > a + 1 {
                for i in a + 1..<b { out[i] = out[a] + (out[b] - out[a]) * Double(i - a) / Double(b - a) }
            }
            return out
        }
    }

    private static func normalized(_ values: [Double], _ low: Double, _ high: Double) -> [Double] {
        guard let min = values.min(), let max = values.max(), max > min else { return values.map { _ in (low + high) / 2 } }
        return values.map { low + ($0 - min) / (max - min) * (high - low) }
    }
}

private struct Estimate {
    var value: Double
    var weight: Double
}

private func average(_ estimates: [Estimate]) -> Double? {
    let total = estimates.reduce(0) { $0 + $1.weight }
    return total > 0 ? estimates.reduce(0) { $0 + $1.value * $1.weight } / total : nil
}
