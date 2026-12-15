import Foundation
import Testing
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

struct ReconstructionTests {
    func run(_ name: String, _ tree: [SIMD3<Double>], _ shots: [Shot], seed: UInt64 = 1) throws -> (rms: Double, worst: Double, count: Int)? {
        var dice = Dice(state: seed)
        let views = shots.map { Mapping.droppingStrays(from: rays(of: tree, $0, dice: &dice), wires: [tree.count]) }
        let start = Date.now
        let found: (poses: [Pose], points: [SIMD3<Double>?])
        do {
            guard let reconstructed = try Mapping.reconstruction(of: views) else {
                print("\(name): flat, \(Date.now.timeIntervalSince(start)) s")
                return nil
            }
            found = reconstructed
        } catch {
            print("\(name): \(error)")
            return nil
        }
        let points = Mapping.droppingStrays(from: found.points, wires: [tree.count], gap: Mapping.strayGapInSpace)
        let result = misfit(points, tree)
        if Mapping.debugging {
            let pairs = zip(points, tree).enumerated().compactMap { i, pt in pt.0.map { (i, $0, pt.1) } }
            let (mf, mt) = (pairs.reduce(SIMD3<Double>.zero) { $0 + $1.1 } / Double(pairs.count), pairs.reduce(SIMD3<Double>.zero) { $0 + $1.2 } / Double(pairs.count))
            let cross = pairs.reduce(simd_double3x3()) { $0 + outer($1.2 - mt, $1.1 - mf) }
            if cross.determinant > 0 {
                let rotation = (0..<40).reduce(cross) { r, _ in (r + r.inverse.transpose) * 0.5 }
                let spread = pairs.reduce(0) { $0 + length_squared($1.1 - mf) }
                let scale = pairs.reduce(0) { $0 + dot($1.2 - mt, rotation * ($1.1 - mf)) } / spread
                let worst = pairs.map { ($0.0, length(mt + scale * (rotation * ($0.1 - mf)) - $0.2) / 2) }.sorted { $0.1 > $1.1 }.prefix(4)
                for (led, miss) in worst {
                    let raw = found.points
                    let around = (max(led - 4, 0)...min(led + 4, tree.count - 1)).map { i -> String in
                        guard let p = raw[i] else { return "\(i):-" }
                        let next = ((i + 1)..<min(i + 6, tree.count)).first { raw[$0] != nil }
                        return next.map { String(format: "%d:%.3f", i, length(raw[$0]! - p) / Double($0 - i)) } ?? "\(i):end"
                    }
                    print("    steps " + around.joined(separator: " "))
                    let seenBy = views.indices.filter { views[$0][led] != nil }
                    let sightings: [Sighting] = seenBy.map { (found.poses[$0], views[$0][led]!) }
                    let truthRays = seenBy.map { length(shots[$0].pose.ray(to: tree[led]) - views[$0][led]!) }
                    print(String(format: "    LED %d off %.3f, seen by %@, parallax %.3f, ray misses vs truth %@, neighbors %@ %@", led, miss, "\(seenBy)", Mapping.parallax(of: sightings), "\(truthRays.map { String(format: "%.4f", $0) })", points[max(led - 1, 0)] == nil ? "-" : "+", points[min(led + 1, tree.count - 1)] == nil ? "-" : "+"))
                }
            }
        }
        let upright = Mapping.upright(points, poses: found.poses)
        let known = zip(upright, tree).compactMap { u, t in u.map { ($0, t) } }
        let middle = known.reduce(SIMD3<Double>.zero) { $0 + $1.1 } / Double(known.count)
        let toFirst = shots[0].pose.center - middle
        let front = normalize(SIMD3(toFirst.x, 0, toFirst.z))
        let right = cross(SIMD3(0, 1, 0), front)
        let heightCorrelation = correlation(known.map(\.0.y), known.map(\.1.y))
        let frontCorrelation = correlation(known.map(\.0.z), known.map { dot($0.1, front) })
        let acrossCorrelation = correlation(known.map(\.0.x), known.map { dot($0.1, right) })
        print(String(format: "%@: rms %.4f worst %.4f placed %d/%d, y %.4f x %.4f z %.4f, %.2f s", name, result.rms, result.worst, result.count, tree.count, heightCorrelation, acrossCorrelation, frontCorrelation, Date.now.timeIntervalSince(start)))
        return result
    }

    func correlation(_ a: [Double], _ b: [Double]) -> Double {
        let (ma, mb) = (a.reduce(0, +) / Double(a.count), b.reduce(0, +) / Double(b.count))
        let cov = zip(a, b).reduce(0) { $0 + ($1.0 - ma) * ($1.1 - mb) }
        let va = a.reduce(0) { $0 + ($1 - ma) * ($1 - ma) }, vb = b.reduce(0) { $0 + ($1 - mb) * ($1 - mb) }
        return cov / (va * vb).squareRoot()
    }

    @Test func prototype() throws {
        let tree = frontHalfTree(ledCount: 400)
        let arc = [
            Shot(pose: standing(at: -25, distance: 2.4, height: 1.0, aim: SIMD3(0.1, 1.1, 0), roll: 2)),
            Shot(pose: standing(at: 5, distance: 2.8, height: 1.3, aim: SIMD3(-0.1, 0.9, 0.1), roll: -3)),
            Shot(pose: standing(at: 30, distance: 2.2, height: 0.9, aim: SIMD3(0, 1.0, -0.1), roll: 1)),
        ]
        _ = try run("front arc, 3 scans", tree, arc)
        _ = try run("front arc, harsh noise", tree, arc.map { var s = $0; s.noise = 0.003; return s })
        _ = try run("front arc, 5% strays", tree, arc.map { var s = $0; s.strays = 0.05; return s })
        _ = try run("front arc, f 10% long", tree, arc.map { var s = $0; s.focalLength *= 1.1; return s })
        _ = try run("front arc, f 10% short", tree, arc.map { var s = $0; s.focalLength *= 0.9; return s })
        _ = try run("two 15 deg apart", tree, [
            Shot(pose: standing(at: -5, distance: 2.5, height: 1.1, roll: 2)),
            Shot(pose: standing(at: 10, distance: 2.6, height: 1.2, aim: SIMD3(0.1, 1, 0), roll: -1)),
        ])
        _ = try run("two 15 deg apart, harsh", tree, [
            Shot(pose: standing(at: -5, distance: 2.5, height: 1.1, roll: 2), noise: 0.003),
            Shot(pose: standing(at: 10, distance: 2.6, height: 1.2, aim: SIMD3(0.1, 1, 0), roll: -1), noise: 0.003),
        ])
        _ = try run("same spot, aimed apart", tree, [
            Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: SIMD3(0, 1, 0))),
            Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: SIMD3(0.3, 1.2, 0), roll: 4)),
        ])
        _ = try run("same spot plus one", tree, [
            Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: SIMD3(0, 1, 0))),
            Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: SIMD3(0.3, 1.2, 0), roll: 4)),
            Shot(pose: standing(at: 35, distance: 2.5, height: 1.1)),
        ])
        let wall = (0..<400).map { (i: Int) -> SIMD3<Double> in
            let (column, row) = (Double(i % 20), Double(i / 20))
            return SIMD3(column / 10 - 1, row / 10, 0.02 * sin(Double(i)))
        }
        _ = try run("flat wall, real baseline", wall, [
            Shot(pose: standing(at: -20, distance: 2.5, height: 1.0), hidesFarSide: false),
            Shot(pose: standing(at: 20, distance: 2.5, height: 1.0), hidesFarSide: false),
        ])
        let full = spiralTree(ledCount: 400)
        let sides: [Double] = [0, 90, 180, 270]
        _ = try run("whole tree, 4 sides", full, sides.map { Shot(pose: standing(at: $0, distance: 2.6, height: 1.1)) })
        let around: [Double] = [0, 60, 120, 180, 240, 300]
        _ = try run("whole tree, 6 scans", full, around.map { (a: Double) -> Shot in
            let pose = standing(at: a + 7, distance: 2.4 + 0.1 * sin(a), height: 1.0 + 0.2 * cos(a), roll: 2 * sin(a * 3))
            return Shot(pose: pose)
        })
        let five: [Double] = [-40, -20, 0, 20, 40]
        _ = try run("front, 5 scans", tree, five.map { Shot(pose: standing(at: $0, distance: 2.5, height: 1.1, roll: 2 * sin($0))) })
    }
}

struct ReconstructionDebug {
    func relative(_ a: Pose, _ b: Pose) -> Pose {
        let rotation = b.rotation * a.rotation.transpose
        let t = b.translation - rotation * a.translation
        return Pose(rotation: rotation, translation: normalize(t))
    }

    func angle(_ a: simd_double3x3, _ b: simd_double3x3) -> Double {
        let m = a * b.transpose
        return acos(max(-1, min(1, (m[0][0] + m[1][1] + m[2][2] - 1) / 2))) * 180 / .pi
    }

    @Test(arguments: [(0.0, 0.0), (0.001, 0.0), (0.0, 0.01), (0.003, 0.0)])
    func eightPoint(noise: Double, strays: Double) {
        let tree = frontHalfTree(ledCount: 400)
        let poses = [standing(at: -25, distance: 2.4, height: 1.0, aim: SIMD3(0.1, 1.1, 0), roll: 2),
                     standing(at: 5, distance: 2.8, height: 1.3, aim: SIMD3(-0.1, 0.9, 0.1), roll: -3),
                     standing(at: 30, distance: 2.2, height: 0.9, aim: SIMD3(0, 1.0, -0.1), roll: 1)]
        var dice = Dice(state: 3)
        let views = poses.map { rays(of: tree, Shot(pose: $0, noise: noise, missing: 0.2, strays: strays), dice: &dice) }
        for (a, b) in [(0, 1), (1, 2), (0, 2)] {
            let pairs = Mapping.shared(views[a], views[b])
            let inliers = Mapping.consensus(pairs, sampling: 8) { sample in
                let e = Mapping.essential(sample)
                return { Mapping.miss($0, e) }
            }
            let found = Mapping.relativePose(inliers.map { pairs[$0] })
            let truth = relative(poses[a], poses[b])
            var poses2: [Pose?] = [Pose(), found]
            let two = [views[a], views[b]]
            var points = Mapping.triangulated(two, poses2)
            let c1 = Mapping.adjust(&poses2, &points, rays: two, holding: [0])
            let c2 = Mapping.adjust(&poses2, &points, rays: two, holding: [0])
            let refined = relative(poses2[0]!, poses2[1]!)
            let scale = length(poses[b].translation - truth.rotation * poses[a].translation)
            var truePoses: [Pose?] = [Pose(), Pose(rotation: truth.rotation, translation: truth.translation)]
            var truePoints: [SIMD3<Double>?] = tree.map { p -> SIMD3<Double>? in (poses[a].rotation * p + poses[a].translation) / scale }
            for led in tree.indices where views[a][led] == nil || views[b][led] == nil { truePoints[led] = nil }
            let c3 = Mapping.adjust(&truePoses, &truePoints, rays: two, holding: [0])
            print(String(format: "   costs: from estimate %.6g then %.6g; from truth %.6g", c1, c2, c3))
            print(String(format: "noise %.3f strays %.2f pair %d-%d: %d shared, rotation off %.3f deg, direction off %.3f deg; adjusted %.3f %.3f", noise, strays, a, b, pairs.count, angle(found.rotation, truth.rotation), acos(min(1, dot(normalize(found.translation), truth.translation))) * 180 / .pi, angle(refined.rotation, truth.rotation), acos(min(1, dot(normalize(refined.translation), truth.translation))) * 180 / .pi))
        }

    }
}

struct ReconstructionSweep {
    @Test(.serialized, arguments: [[9]])
    func sweep(seeds: [Int]) throws {
        Mapping.debugging = true
        for seed in seeds.map(UInt64.init) {
            var dice = Dice(state: seed * 7919 + 13)
            let frontOnly = dice.next() < 0.6
            let ledCount = Int(dice.between(200, 600))
            let tree = frontOnly ? frontHalfTree(ledCount: ledCount) : spiralTree(ledCount: ledCount)
            let count = Int(dice.between(2, 6))
            let arc = dice.between(25, frontOnly ? 110 : 300)
            let middle = dice.between(-30, 30)
            let noise = dice.between(0.0005, 0.003)
            let strays = dice.between(0, 0.04)
            let missing = dice.between(0, 0.3)
            let shots = (0..<count).map { n -> Shot in
                let angle = middle - arc / 2 + arc * Double(n) / Double(count - 1) + dice.between(-5, 5)
                let aim = SIMD3(dice.between(-0.2, 0.2), dice.between(0.8, 1.2), dice.between(-0.2, 0.2))
                let pose = standing(at: angle, distance: dice.between(1.9, 3.2), height: dice.between(0.6, 1.6), aim: aim, roll: dice.between(-4, 4))
                return Shot(pose: pose, noise: noise, missing: missing, strays: strays)
            }
            Mapping.truth = shots.map(\.pose)
            let name = String(format: "seed %d %@ %d LEDs %d scans arc %.0f noise %.4f strays %.3f missing %.2f", seed, frontOnly ? "front" : "whole", ledCount, count, arc, noise, strays, missing)
            if let result = try ReconstructionTests().run(name, tree, shots, seed: seed) {
                if result.rms > 0.03 || result.worst > 0.15 { print("  ^ BAD") }
            }
        }
    }
}
