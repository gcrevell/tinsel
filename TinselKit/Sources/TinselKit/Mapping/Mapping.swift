import Foundation
import simd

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

/// The LEDs one scan found, from wherever the camera was.
public struct MappingView: Sendable {
    /// How far the lens is from the photo, in image heights.
    public var focalLength: Double
    /// The middle of the photo, in image heights from the left.
    public var center: Double
    /// One for each LED in the group, nil where it wasn't found.
    public var spots: [Spot?]
    /// Which way was down during the scan, as a unit vector right, down and ahead in its photos, or nil where the
    /// camera couldn't tell.
    public var down: SIMD3<Double>?

    public init(focalLength: Double, center: Double, spots: [Spot?], down: SIMD3<Double>? = nil) {
        self.focalLength = focalLength
        self.center = center
        self.spots = spots
        self.down = down
    }

    /// The ray from the camera to each spot, as its slope: right and down per step ahead.
    var rays: [SIMD2<Double>?] {
        spots.map { $0.map { SIMD2($0.x - center, $0.y - 0.5) / focalLength } }
    }
}

/// A light's or group's layout worked out from the scans `capture` found, before it's saved.
public struct MappedLayout: Sendable {
    public var points: [Layout.Point]
    /// The scan that saw each LED most clearly, or nil where none did and it went between its neighbors.
    public var seenBy: [Int?]
    /// Whether the scans were all taken from about the same spot, so the layout has no depth.
    public var isFlat: Bool
    /// The scans that didn't line up with the others, which the layout leaves out.
    public var leftOut: [Int]

    public var stage: [LEDPoint] { points.enumerated().map { LEDPoint(x: $1.x, y: $1.y, z: $1.z, index: $0) } }
}

public enum Mapping {
    /// The group's layout from scans taken anywhere around it: y from 0 at the lowest LED to 1 at the highest, and x
    /// and z to the right and toward where the first scan was taken, scaled alike to fit -1 to 1. Where each scan was
    /// taken is worked out from the LEDs they share, and each LED two scans saw from far enough apart is placed where
    /// their rays to it meet. An LED one scan saw goes on its ray, as far along as its neighbors on the wire are, and
    /// one no scan saw goes between them. Scans from about the same spot make a flat layout. A scan that doesn't line
    /// up with the others is left out. `wires` is each light's LED count, in group order.
    public static func layout(from views: [MappingView], wires: [Int]) throws -> MappedLayout {
        let count = wires.reduce(0, +)
        guard !views.isEmpty else { throw LightError("Scan the tree at least once to map it") }
        for (n, view) in views.enumerated() where view.spots.count != count {
            throw LightError("Scan \(n + 1) has \(view.spots.count) LEDs, not the group's \(count)")
        }
        var views = views.map { droppingStrays(from: $0, wires: wires) }
        let rays = views.map(\.rays)
        let places: [SIMD3<Double>?]
        let leftOut: [Int]
        let found = reconstruction(of: rays)
        if let found {
            places = upright(
                onRays(droppingStrays(from: found.points, wires: wires, gap: strayGapInSpace), rays: rays, poses: found.poses, wires: wires),
                poses: found.poses, downs: views.map(\.down))
            leftOut = found.poses.indices.filter { found.poses[$0] == nil }
        } else {
            let flat = flat(rays)
            (places, leftOut) = (upright(flat.places, down: views[0].down), flat.leftOut)
        }
        for view in leftOut { views[view].spots = views[view].spots.map { _ in nil } }
        let placed = filled(places, wires: wires)
        var start = 0
        for (light, size) in wires.enumerated() {
            guard placed[start] != nil else {
                throw LightError(
                    "No scan found any LEDs on light \(light + 1) of \(wires.count). "
                        + "Scan again in a darker room, with the whole light in view.")
            }
            start += size
        }
        let points = placed.map { $0! }
        let (xs, ys, zs) = (points.map(\.x), points.map(\.y), points.map(\.z))
        let bottom = SIMD3((xs.min()! + xs.max()!) / 2, ys.min()!, (zs.min()! + zs.max()!) / 2)
        let height = ys.max()! - ys.min()!
        let reach = max(xs.max()! - xs.min()!, zs.max()! - zs.min()!) / 2
        return MappedLayout(
            points: points.map { point in
                let from = point - bottom
                return Layout.Point(x: reach > 0 ? from.x / reach : 0, y: height > 0 ? from.y / height : 0.5, z: reach > 0 ? from.z / reach : 0)
            },
            seenBy: clearestScans(of: views, count: count),
            isFlat: found == nil, leftOut: leftOut)
    }

    /// The scan that saw each LED most clearly, leaving out strays as `layout` does, or nil where no scan saw it.
    public static func clearestScans(of views: [MappingView], wires: [Int]) -> [Int?] {
        clearestScans(of: views.map { droppingStrays(from: $0, wires: wires) }, count: wires.reduce(0, +))
    }

    private static func clearestScans(of views: [MappingView], count: Int) -> [Int?] {
        (0..<count).map { led in
            views.indices.compactMap { view in views[view].spots[led].map { (view: view, strength: $0.strength) } }
                .max { $0.strength < $1.strength }?.view
        }
    }

    /// Each LED's ray from the first scan, or where another scan's ray to it falls in the first scan's photo, for
    /// scans taken from about the same spot, or of something flat. A scan that shares too few LEDs with the first to
    /// tell where they fall is left out.
    static func flat(_ rays: [[SIMD2<Double>?]]) -> (places: [SIMD2<Double>?], leftOut: [Int]) {
        var (places, leftOut) = (rays[0], [Int]())
        for view in rays.indices.dropFirst() {
            let leds = rays[0].indices.filter { rays[0][$0] != nil && rays[view][$0] != nil }
            let pairs = leds.map { (rays[view][$0]!, rays[0][$0]!) }
            let agreed = pairs.count < minimumShared ? [] : consensus(pairs, sampling: 4) { sample in
                let h = homography(sample)
                return { length(carried($0.0, by: h) - $0.1) }
            }
            guard agreed.count >= minimumShared else {
                leftOut.append(view)
                continue
            }
            let carry = homography(agreed.map { pairs[$0] })
            for led in places.indices where places[led] == nil {
                places[led] = rays[view][led].map { carried($0, by: carry) }
            }
        }
        return (places, leftOut)
    }

    /// `rays` from the first scan turned so down in its photos points straight down, where it's known, and y is up.
    static func upright(_ rays: [SIMD2<Double>?], down: SIMD3<Double>?) -> [SIMD3<Double>?] {
        let across = down.map { SIMD2($0.x, $0.y) }
        let level = across.flatMap { length($0) > 0.5 ? normalize($0) : nil } ?? SIMD2(0, 1)
        return rays.map { $0.map { SIMD3(level.y * $0.x - level.x * $0.y, -(level.x * $0.x + level.y * $0.y), 0) } }
    }

    /// `points`, with each LED that has none but some scan saw put on the ray of the scan that saw it nearest to where
    /// its neighbors on the wire are, as far along as they are.
    static func onRays(_ points: [SIMD3<Double>?], rays: [[SIMD2<Double>?]], poses: [Pose?], wires: [Int]) -> [SIMD3<Double>?] {
        let between = filled(points, wires: wires)
        let known = points.compactMap { $0 }
        let typical = poses.map { pose in
            let depths = pose.map { pose in known.map(pose.depth).filter { $0 > 0 }.sorted() } ?? []
            return depths.isEmpty ? 1 : depths[depths.count / 2]
        }
        return points.indices.map { led in
            if let point = points[led] { return point }
            let candidates = poses.indices.compactMap { view -> SIMD3<Double>? in
                guard let pose = poses[view], let ray = rays[view][led] else { return nil }
                let direction = pose.rotation.transpose * SIMD3(ray, 1)
                let along = between[led].map { dot($0 - pose.center, direction) / length_squared(direction) } ?? 0
                return pose.center + (along > 0 ? along : typical[view]) * direction
            }
            guard let near = between[led] else { return candidates.first }
            return candidates.min { length($0 - near) < length($1 - near) }
        }
    }

    /// `places`, with each missing one put between its nearest neighbors on the same wire, or beside the nearest one
    /// at either end. A wire with none stays empty.
    static func filled<Place: SIMD>(_ places: [Place?], wires: [Int]) -> [Place?] where Place.Scalar == Double {
        var start = 0
        return wires.flatMap { size in
            defer { start += size }
            let wire = Array(places[start..<start + size])
            let known = wire.indices.filter { wire[$0] != nil }
            guard let first = known.first, let last = known.last else { return wire }
            var out = wire
            for i in 0..<first { out[i] = wire[first] }
            for i in last..<size { out[i] = wire[last] }
            for (a, b) in zip(known, known.dropFirst()) where b > a + 1 {
                for i in a + 1..<b { out[i] = wire[a]! + (wire[b]! - wire[a]!) * Place(repeating: Double(i - a) / Double(b - a)) }
            }
            return out
        }
    }
}
