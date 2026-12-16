import Foundation
import simd
@testable import TinselKit

/// A repeatable stream of random numbers.
struct Dice {
    var state: UInt64
    mutating func next() -> Double {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }
    mutating func between(_ low: Double, _ high: Double) -> Double { low + (high - low) * next() }
    mutating func normal() -> Double { (-2 * log(max(next(), 1e-300))).squareRoot() * cos(2 * .pi * next()) }
}

/// A leaning cone of LEDs wound ten times around, 2 m tall.
func spiralTree(ledCount: Int) -> [SIMD3<Double>] {
    (0..<ledCount).map { i in
        let t = Double(i) / Double(ledCount)
        let radius = 0.7 * (1 - t) + 0.05
        let angle = t * 10 * 2 * .pi
        return SIMD3(radius * cos(angle) + 0.2 * t * t, 2 * t, radius * sin(angle))
    }
}

/// LEDs wound back and forth across the front half of a cone 2 m tall, as on a tree against a wall.
func frontHalfTree(ledCount: Int) -> [SIMD3<Double>] {
    (0..<ledCount).map { i in
        let t = Double(i) / Double(ledCount)
        let radius = 0.75 * (1 - t) + 0.05
        let pass = (t * 12).truncatingRemainder(dividingBy: 2)
        let angle = (abs(pass - 1) * 2 - 1) * .pi / 2 * 0.95
        return SIMD3(radius * sin(angle), 2 * t, radius * cos(angle))
    }
}

/// A camera standing `distance` m from the trunk, `angle` degrees around to the right of the front, `height` m up,
/// aimed at `aim` and turned `roll` degrees clockwise.
func standing(at angle: Double, distance: Double, height: Double, aim: SIMD3<Double> = SIMD3(0, 1, 0), roll: Double = 0) -> Pose {
    let radians = angle * .pi / 180
    let center = SIMD3(distance * sin(radians), height, distance * cos(radians))
    let forward = normalize(aim - center)
    var right = normalize(cross(forward, SIMD3(0, 1, 0)))
    var down = cross(forward, right)
    let tilt = roll * .pi / 180
    (right, down) = (cos(tilt) * right + sin(tilt) * down, cos(tilt) * down - sin(tilt) * right)
    let rotation = simd_double3x3(rows: [right, down, forward])
    return Pose(rotation: rotation, translation: -(rotation * center))
}

struct Shot {
    var pose: Pose
    var noise = 0.001
    var missing = 0.2
    var strays = 0.01
    /// How far the lens is from the photo, in image heights, for a phone held upright.
    var focalLength = 0.75
    var hidesFarSide = true
    /// How far off the phone's sense of down is, in radians each way, or nil where it has none.
    var downError: Double? = 0.01
}

/// The rays a scan finds: each LED in the photo that faces the camera, a little off, with some missed and some
/// mistaken for a spot somewhere else.
func rays(of tree: [SIMD3<Double>], _ shot: Shot, dice: inout Dice) -> [SIMD2<Double>?] {
    let reach = SIMD2(0.28125, 0.5) / shot.focalLength
    return tree.map { point in
        let outward = normalize(SIMD3(point.x, 0, point.z))
        let toCamera = normalize(shot.pose.center - point)
        guard !shot.hidesFarSide || dot(outward, toCamera) > -0.2 else { return nil }
        guard dice.next() >= shot.missing else { return nil }
        if dice.next() < shot.strays { return SIMD2(dice.between(-reach.x, reach.x), dice.between(-reach.y, reach.y)) }
        guard shot.pose.depth(of: point) > 0 else { return nil }
        let ray = shot.pose.ray(to: point) + SIMD2(dice.normal(), dice.normal()) * shot.noise / shot.focalLength
        return abs(ray.x) < reach.x && abs(ray.y) < reach.y ? ray : nil
    }
}

/// How far, in tree heights, the reconstruction's points are from the tree's once it's moved, turned and scaled to
/// fit it best: the root mean square and the worst.
func misfit(_ found: [SIMD3<Double>?], _ tree: [SIMD3<Double>]) -> (rms: Double, worst: Double, count: Int) {
    let pairs = zip(found, tree).compactMap { f, t in f.map { ($0, t) } }
    let (mf, mt) = (pairs.reduce(.zero) { $0 + $1.0 } / Double(pairs.count), pairs.reduce(.zero) { $0 + $1.1 } / Double(pairs.count))
    let cross = pairs.reduce(simd_double3x3()) { $0 + outer($1.1 - mt, $1.0 - mf) }
    guard cross.determinant > 0 else { return (.infinity, .infinity, pairs.count) }
    let rotation = (0..<40).reduce(cross) { r, _ in (r + r.inverse.transpose) * 0.5 }
    let spread = pairs.reduce(0) { $0 + length_squared($1.0 - mf) }
    let scale = pairs.reduce(0) { $0 + dot($1.1 - mt, rotation * ($1.0 - mf)) } / spread
    let misses = pairs.map { length(mt + scale * (rotation * ($0.0 - mf)) - $0.1) / 2 }
    return ((misses.reduce(0) { $0 + $1 * $1 } / Double(misses.count)).squareRoot(), misses.max()!, pairs.count)
}

/// What a scan from `shot` finds, in a photo taken with the phone held upright, which the layout takes to have
/// been taken with a lens 0.75 image heights from it.
func scan(of tree: [SIMD3<Double>], _ shot: Shot, seed: UInt64 = 1) -> MappingView {
    var dice = Dice(state: seed)
    let center = 0.28125
    let spots = rays(of: tree, shot, dice: &dice).map { $0.map { Spot(x: center + shot.focalLength * $0.x, y: 0.5 + shot.focalLength * $0.y) } }
    return MappingView(focalLength: 0.75, center: center, spots: spots, down: down(from: shot, dice: &dice))
}

/// Which way the phone thinks is down for `shot`.
func down(from shot: Shot, dice: inout Dice) -> SIMD3<Double>? {
    shot.downError.map { error in
        normalize(shot.pose.rotation * SIMD3(0, -1, 0) + SIMD3(dice.normal(), dice.normal(), dice.normal()) * error)
    }
}

/// The largest difference on any axis between each LED of a layout and the tree it maps, with the tree scaled the
/// way layouts are and seen from the front.
func errors(_ layout: [Layout.Point], _ tree: [SIMD3<Double>]) -> [Double] {
    let (xs, ys, zs) = (tree.map(\.x), tree.map(\.y), tree.map(\.z))
    let reach = max(xs.max()! - xs.min()!, zs.max()! - zs.min()!) / 2
    let (middleX, middleZ) = ((xs.max()! + xs.min()!) / 2, (zs.max()! + zs.min()!) / 2)
    return zip(layout, tree).map { point, truth in
        max(
            abs(point.x - (truth.x - middleX) / reach), abs(point.y - (truth.y - ys.min()!) / (ys.max()! - ys.min()!)),
            abs(point.z - (truth.z - middleZ) / reach))
    }
}

func worstError(_ layout: [Layout.Point], _ tree: [SIMD3<Double>]) -> Double { errors(layout, tree).max()! }

/// How closely `b` rises and falls with `a`, from -1 to 1.
func correlation(_ a: [Double], _ b: [Double]) -> Double {
    let (meanA, meanB) = (a.reduce(0, +) / Double(a.count), b.reduce(0, +) / Double(b.count))
    let both = zip(a, b).reduce(0) { $0 + ($1.0 - meanA) * ($1.1 - meanB) }
    let spreads = a.reduce(0) { $0 + ($1 - meanA) * ($1 - meanA) } * b.reduce(0) { $0 + ($1 - meanB) * ($1 - meanB) }
    return both / spreads.squareRoot()
}
