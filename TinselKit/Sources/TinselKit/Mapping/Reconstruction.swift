import simd

/// Where a scan's camera was. It sees a point at `rotation * point + translation`, with x to the right, y down and z
/// straight ahead.
struct Pose {
    var rotation = matrix_identity_double3x3
    var translation = SIMD3<Double>.zero

    var center: SIMD3<Double> { -(rotation.transpose * translation) }

    func depth(of point: SIMD3<Double>) -> Double { (rotation * point + translation).z }

    /// Where `point` shows up in the camera's photo, as the slope of the ray to it: right and down per step ahead.
    func ray(to point: SIMD3<Double>) -> SIMD2<Double> {
        let seen = rotation * point + translation
        return SIMD2(seen.x, seen.y) / seen.z
    }

    var inverse: Pose { Pose(rotation: rotation.transpose, translation: -(rotation.transpose * translation)) }

    func moved(turn: SIMD3<Double>, by move: SIMD3<Double>) -> Pose {
        let angle = length(turn)
        let turning = angle > 0 ? simd_double3x3(simd_quatd(angle: angle, axis: turn / angle)) : matrix_identity_double3x3
        return Pose(rotation: turning * rotation, translation: turning * translation + move)
    }
}

/// A ray from a scan's camera toward an LED.
typealias Sighting = (pose: Pose, ray: SIMD2<Double>)

/// What two scans that share enough LEDs say of each other: the second's camera as seen from the first's, a distance
/// of 1 away, the LEDs they agree on, and how much they say of how deep the tree is.
struct Pairing {
    var first: Int
    var second: Int
    var pose: Pose
    var agreed: [Int]
    var score: Double
}

extension Mapping {
    /// How many LEDs two scans need to share before one can be placed from the other.
    static let minimumShared = 12
    /// How far apart, in radians, two rays to an LED need to be before they say how far away it is.
    static let minimumParallax = 0.1
    /// How far off a ray can be, as a slope, before it pulls on a fit less than in proportion.
    static let looseness = 0.004
    /// How far off a ray can be, as a slope, before it's taken for a mistaken spot.
    static let strayRay = 0.02
    /// The share of a scan's rays that can miss by more than `strayRay` before it's taken not to line up with the
    /// others.
    static let misfitShare = 0.1
    /// How far off a ray can be, as a slope, and still fit a model fit to others.
    static let fitTolerance = 0.01
    /// How large a share of the LEDs two scans agree on a homography has to fit for them to be taken for photos of
    /// something flat, or from one spot.
    static let flatShare = 0.9

    /// The point nearest every sighting's ray.
    static func intersection(of sightings: [Sighting]) -> SIMD3<Double> {
        var (sum, target) = (simd_double3x3(), SIMD3<Double>.zero)
        for sighting in sightings {
            let direction = normalize(sighting.pose.rotation.transpose * SIMD3(sighting.ray, 1))
            let across = matrix_identity_double3x3 - outer(direction, direction)
            sum += across
            target += across * sighting.pose.center
        }
        return sum.inverse * target
    }

    /// The widest angle between any two of the sightings' rays.
    static func parallax(of sightings: [Sighting]) -> Double {
        let directions = sightings.map { normalize($0.pose.rotation.transpose * SIMD3($0.ray, 1)) }
        let closest = directions.flatMap { a in directions.map { dot(a, $0) } }.min() ?? 1
        return acos(min(1, closest))
    }

    /// Where each LED is, from the sightings of it by the placed scans, or nil where fewer than two saw it, or their
    /// rays are too nearly parallel to say how far away it is.
    static func triangulated(_ rays: [[SIMD2<Double>?]], _ poses: [Pose?]) -> [SIMD3<Double>?] {
        let count = rays.first?.count ?? 0
        return (0..<count).map { led -> SIMD3<Double>? in
            let sightings: [Sighting] = rays.indices.compactMap { view in
                poses[view].flatMap { pose in rays[view][led].map { (pose, $0) } }
            }
            guard sightings.count >= 2, parallax(of: sightings) >= minimumParallax else { return nil }
            let point = intersection(of: sightings)
            return sightings.allSatisfy { $0.pose.depth(of: point) > 0 } ? point : nil
        }
    }

    /// The eigenvalues of the symmetric `matrix`, smallest first, each with its unit eigenvector, by Jacobi's method.
    static func eigen(_ matrix: [[Double]]) -> [(value: Double, vector: [Double])] {
        let n = matrix.count
        var (a, v) = (matrix, (0..<n).map { i in (0..<n).map { $0 == i ? 1.0 : 0 } })
        for _ in 0..<60 {
            let off = (0..<n).reduce(0.0) { sum, p in (p + 1..<n).reduce(sum) { $0 + a[p][$1] * a[p][$1] } }
            let size = (0..<n).reduce(0.0) { $0 + a[$1][$1] * a[$1][$1] }
            guard off > 1e-30 * size else { break }
            for p in 0..<n {
                for q in p + 1..<n where a[p][q] != 0 {
                    let theta = (a[q][q] - a[p][p]) / (2 * a[p][q])
                    let t = (theta < 0 ? -1.0 : 1) / (abs(theta) + (theta * theta + 1).squareRoot())
                    let (c, s) = (1 / (t * t + 1).squareRoot(), t / (t * t + 1).squareRoot())
                    for k in 0..<n { (a[k][p], a[k][q]) = (c * a[k][p] - s * a[k][q], s * a[k][p] + c * a[k][q]) }
                    for k in 0..<n { (a[p][k], a[q][k]) = (c * a[p][k] - s * a[q][k], s * a[p][k] + c * a[q][k]) }
                    for k in 0..<n { (v[k][p], v[k][q]) = (c * v[k][p] - s * v[k][q], s * v[k][p] + c * v[k][q]) }
                }
            }
        }
        return (0..<n).map { i in (a[i][i], v.map { $0[i] }) }.sorted { $0.value < $1.value }
    }

    /// The unit vector `x` that makes the sum of each row's dot product with it squared smallest.
    static func nullVector(of rows: [[Double]]) -> [Double] {
        let n = rows.first?.count ?? 0
        var products = [[Double]](repeating: [Double](repeating: 0, count: n), count: n)
        for row in rows {
            for i in 0..<n where row[i] != 0 {
                for j in 0..<n { products[i][j] += row[i] * row[j] }
            }
        }
        return eigen(products)[0].vector
    }

    /// The homography that best carries each first ray of `pairs` onto its second.
    static func homography(_ pairs: [(SIMD2<Double>, SIMD2<Double>)]) -> simd_double3x3 {
        let (from, to) = (conditioning(pairs.map(\.0)), conditioning(pairs.map(\.1)))
        let h = nullVector(of: pairs.flatMap { p, q -> [[Double]] in
            let (p, q) = (conditioned(p, by: from), conditioned(q, by: to))
            let (x, y): ([Double], [Double]) = ([p.x, p.y, 1], [-q.x * p.x, -q.x * p.y, -q.x])
            return [x + [0, 0, 0] + y, [0, 0, 0] + x + [-q.y * p.x, -q.y * p.y, -q.y]]
        })
        return to.inverse * simd_double3x3(rows: [SIMD3(h[0], h[1], h[2]), SIMD3(h[3], h[4], h[5]), SIMD3(h[6], h[7], h[8])]) * from
    }

    /// The matrix that moves and scales `rays` to center them on 0 at an average of √2 from it, which the linear fits
    /// need to be accurate.
    static func conditioning(_ rays: [SIMD2<Double>]) -> simd_double3x3 {
        let middle = rays.reduce(.zero, +) / Double(rays.count)
        let scale = 2.0.squareRoot() * Double(rays.count) / rays.reduce(0) { $0 + length($1 - middle) }
        return simd_double3x3(rows: [SIMD3(scale, 0, -scale * middle.x), SIMD3(0, scale, -scale * middle.y), SIMD3(0, 0, 1)])
    }

    static func conditioned(_ ray: SIMD2<Double>, by matrix: simd_double3x3) -> SIMD2<Double> {
        let moved = matrix * SIMD3(ray, 1)
        return SIMD2(moved.x, moved.y)
    }

    static func carried(_ ray: SIMD2<Double>, by homography: simd_double3x3) -> SIMD2<Double> {
        let mapped = homography * SIMD3(ray, 1)
        return SIMD2(mapped.x, mapped.y) / mapped.z
    }

    /// The essential matrix that best fits rays to the same LEDs from two cameras, by the eight-point algorithm.
    static func essential(_ pairs: [(SIMD2<Double>, SIMD2<Double>)]) -> simd_double3x3 {
        let (from, to) = (conditioning(pairs.map(\.0)), conditioning(pairs.map(\.1)))
        let e = nullVector(of: pairs.map { p, q in
            let (p, q) = (conditioned(p, by: from), conditioned(q, by: to))
            return [q.x * p.x, q.x * p.y, q.x, q.y * p.x, q.y * p.y, q.y, p.x, p.y, 1]
        })
        return to.transpose * simd_double3x3(rows: [SIMD3(e[0], e[1], e[2]), SIMD3(e[3], e[4], e[5]), SIMD3(e[6], e[7], e[8])]) * from
    }

    /// How far, as a slope, a pair of rays is from fitting `essential`, by Sampson's approximation.
    static func miss(_ pair: (SIMD2<Double>, SIMD2<Double>), _ essential: simd_double3x3) -> Double {
        let (p, q) = (SIMD3(pair.0, 1), SIMD3(pair.1, 1))
        let (ep, eq) = (essential * p, essential.transpose * q)
        return abs(dot(q, ep)) / (ep.x * ep.x + ep.y * ep.y + eq.x * eq.x + eq.y * eq.y).squareRoot()
    }

    /// The indices of the pairs that the best of many fits to a few of them at a time leaves within `fitTolerance`,
    /// by RANSAC.
    static func consensus(
        _ pairs: [(SIMD2<Double>, SIMD2<Double>)], sampling size: Int,
        misses: ([(SIMD2<Double>, SIMD2<Double>)]) -> ((SIMD2<Double>, SIMD2<Double>)) -> Double
    ) -> [Int] {
        var state: UInt64 = 1
        var best: [Int] = []
        for _ in 0..<200 {
            var sample = Set<Int>()
            while sample.count < size {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                sample.insert(Int(state >> 33) % pairs.count)
            }
            let miss = misses(sample.map { pairs[$0] })
            let fits = pairs.indices.filter { miss(pairs[$0]) < fitTolerance }
            if fits.count > best.count { best = fits }
        }
        return best
    }

    /// The second scan's camera as seen from the first's, from the rays each has to the same LEDs, a distance of 1
    /// away: of the four their essential matrix allows, the one that has the LEDs ahead of both cameras.
    static func relativePose(_ pairs: [(SIMD2<Double>, SIMD2<Double>)]) -> Pose {
        let essential = essential(pairs)
        let square = essential.transpose * essential
        let axes = eigen((0..<3).map { r in (0..<3).map { square[$0][r] } }).map { SIMD3($0.vector[0], $0.vector[1], $0.vector[2]) }
        var v = simd_double3x3(columns: (axes[2], axes[1], axes[0]))
        if v.determinant < 0 { v.columns.2 = -v.columns.2 }
        let (u0, u1) = (normalize(essential * v.columns.0), normalize(essential * v.columns.1))
        let u = simd_double3x3(columns: (u0, u1, cross(u0, u1)))
        let w = simd_double3x3(rows: [SIMD3(0, -1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, 1)])
        let candidates = [u * w * v.transpose, u * w.transpose * v.transpose].flatMap { rotation in
            [u.columns.2, -u.columns.2].map { Pose(rotation: rotation, translation: $0) }
        }
        func ahead(_ pose: Pose) -> Int {
            pairs.count { p, q in
                let point = intersection(of: [(Pose(), p), (pose, q)])
                return point.z > 0 && pose.depth(of: point) > 0
            }
        }
        return candidates.max { ahead($0) < ahead($1) }!
    }

    static func shared(_ a: [SIMD2<Double>?], _ b: [SIMD2<Double>?]) -> [(SIMD2<Double>, SIMD2<Double>)] {
        zip(a, b).compactMap { p, q in p.flatMap { p in q.map { (p, $0) } } }
    }

    /// Each pair of scans that share enough LEDs, leaving out those a homography fits nearly as well as an essential
    /// matrix: photos of something flat, or from one spot, which say nothing of how deep the tree is. A pair scores
    /// higher the more LEDs it agrees on and the wider apart its rays to them are.
    static func pairings(of rays: [[SIMD2<Double>?]]) -> [Pairing] {
        rays.indices.flatMap { a in
            (a + 1..<rays.count).compactMap { b -> Pairing? in
                let leds = rays[a].indices.filter { rays[a][$0] != nil && rays[b][$0] != nil }
                guard leds.count >= minimumShared else { return nil }
                let pairs = leds.map { (rays[a][$0]!, rays[b][$0]!) }
                let agreed = consensus(pairs, sampling: 8) { sample in
                    let e = essential(sample)
                    return { miss($0, e) }
                }
                let flat = consensus(pairs, sampling: 4) { sample in
                    let h = homography(sample)
                    return { length(carried($0.0, by: h) - $0.1) }
                }
                guard agreed.count >= minimumShared, Double(flat.count) < flatShare * Double(agreed.count) else { return nil }
                let pose = relativePose(agreed.map { pairs[$0] })
                let angles = agreed.compactMap { i -> Double? in
                    let sightings = [(Pose(), pairs[i].0), (pose, pairs[i].1)]
                    let point = intersection(of: sightings)
                    return point.z > 0 && pose.depth(of: point) > 0 ? parallax(of: sightings) : nil
                }.sorted()
                guard angles.count >= minimumShared else { return nil }
                let score = Double(angles.count) * min(angles[angles.count / 2], 0.25)
                return Pairing(first: a, second: b, pose: pose, agreed: agreed.map { leds[$0] }, score: score)
            }
        }
    }

    /// The camera of a scan not yet placed, from its rays to LEDs already placed: the best fit found starting from
    /// each placed camera, turned around the LEDs by each eighth of a turn.
    static func resection(_ rays: [SIMD2<Double>?], points: [SIMD3<Double>?], placed: [Pose]) -> Pose {
        let known = points.compactMap { $0 }
        let middle = known.reduce(.zero, +) / Double(known.count)
        var best: (cost: Double, pose: Pose)?
        for start in placed {
            let up = -(start.rotation.transpose.columns.1)
            for eighth in 0..<8 {
                let turn = simd_double3x3(simd_quatd(angle: Double(eighth) * .pi / 4, axis: up))
                var poses: [Pose?] = [Pose(rotation: start.rotation * turn, translation: start.translation + start.rotation * (middle - turn * middle))]
                var fixed = points
                let cost = adjust(&poses, &fixed, rays: [rays], movingPoints: false)
                if cost < best?.cost ?? .infinity { best = (cost, poses[0]!) }
            }
        }
        return best!.pose
    }

    /// The camera of a scan not yet placed, from a pairing with a placed scan, `partner`: turned and moved as the
    /// pairing says, as far as puts the LEDs they agree on as far from the partner's camera as those already placed.
    static func relativeResection(
        _ pairing: Pairing, partner: Int, rays: [[SIMD2<Double>?]], poses: [Pose?], points: [SIMD3<Double>?]
    ) -> Pose {
        let relative = pairing.first == partner ? pairing.pose : pairing.pose.inverse
        let other = pairing.first == partner ? pairing.second : pairing.first
        let depths = pairing.agreed.map { led in
            intersection(of: [(Pose(), rays[partner][led]!), (relative, rays[other][led]!)]).z
        }.filter { $0 > 0 }.sorted()
        let placed = points.indices.compactMap { led in rays[partner][led].flatMap { _ in points[led].map(poses[partner]!.depth) } }
            .filter { $0 > 0 }.sorted()
        let scale = placed.isEmpty || depths.isEmpty ? 1 : placed[placed.count / 2] / depths[depths.count / 2]
        let start = poses[partner]!
        return Pose(
            rotation: relative.rotation * start.rotation,
            translation: relative.rotation * start.translation + scale * relative.translation)
    }

    /// Every scan's camera and every LED seen clearly from two of them, in the first scan's camera's frame, scaled
    /// so its first baseline is 1. Nil when no two scans are far enough apart to say how deep the tree is.
    static func reconstruction(of rays: [[SIMD2<Double>?]]) throws -> (poses: [Pose], points: [SIMD3<Double>?])? {
        let pairings = pairings(of: rays)
        guard let first = pairings.max(by: { $0.score < $1.score }) else { return nil }
        let a = first.first
        if debugging { print("  start \(first.first)-\(first.second), \(first.agreed.count) agreed") }
        var poses = [Pose?](repeating: nil, count: rays.count)
        (poses[first.first], poses[first.second]) = (Pose(), first.pose)
        var start = rays.map { $0.map { _ -> SIMD2<Double>? in nil } }
        for led in first.agreed { (start[first.first][led], start[first.second][led]) = (rays[first.first][led], rays[first.second][led]) }
        var points = triangulated(start, poses)
        report("pair", poses, a)
        adjust(&poses, &points, rays: rays, holding: [a])
        report("pair adjusted", poses, a)
        while true {
            let unplaced = rays.indices.filter { poses[$0] == nil }.map { view in
                (view: view, shared: zip(rays[view], points).count { $0 != nil && $1 != nil })
            }
            guard let next = unplaced.max(by: { $0.shared < $1.shared }) else { break }
            var tries: [(view: Int, pose: () -> Pose)] = []
            if next.shared >= minimumShared {
                tries.append((next.view, { resection(rays[next.view], points: points, placed: poses.compactMap { $0 }) }))
            }
            let bridges = pairings.filter { (poses[$0.first] == nil) != (poses[$0.second] == nil) }.sorted { $0.score > $1.score }
            tries += bridges.map { bridge in
                let partner = poses[bridge.first] == nil ? bridge.second : bridge.first
                let view = partner == bridge.first ? bridge.second : bridge.first
                return (view, { relativeResection(bridge, partner: partner, rays: rays, poses: poses, points: points) })
            }
            guard !tries.isEmpty else {
                throw LightError(
                    "Scan \(next.view + 1) shares too few LEDs with the other scans. "
                        + "Remove it and scan again from nearer where you took the others.")
            }
            var placed = false
            for (view, pose) in tries {
                var (triedPoses, triedPoints) = (poses, points)
                triedPoses[view] = pose()
                triedPoints = triangulated(rays, triedPoses)
                adjust(&triedPoses, &triedPoints, rays: rays, holding: [a])
                let shares = rays.indices.filter { triedPoses[$0] != nil }.map { v in
                    let misses = rays[v].indices.compactMap { led in
                        rays[v][led].flatMap { ray in triedPoints[led].map { length(triedPoses[v]!.ray(to: $0) - ray) } }
                    }.sorted()
                    return (v, Double(misses.count { $0 > strayRay }) / Double(max(misses.count, 1)), misses.isEmpty ? 0 : misses[misses.count / 2])
                }
                if debugging {
                    print("  try \(view): " + shares.map { String(format: "%d %.3f %.4f", $0.0, $0.1, $0.2) }.joined(separator: ", "))
                    report("    tried", triedPoses, a)
                }
                guard shares.allSatisfy({ $0.1 <= misfitShare }) else { continue }
                (poses, points) = (triedPoses, triedPoints)
                placed = true
                break
            }
            guard placed else {
                throw LightError(
                    "Scan \(next.view + 1) doesn't line up with the other scans. "
                        + "Remove it and scan again from nearer where you took the others.")
            }
        }
        var kept = rays
        for view in rays.indices {
            for led in rays[view].indices {
                guard let ray = rays[view][led], let point = points[led] else { continue }
                if length(poses[view]!.ray(to: point) - ray) > strayRay || poses[view]!.depth(of: point) <= 0 { kept[view][led] = nil }
            }
        }
        points = triangulated(kept, poses)
        adjust(&poses, &points, rays: kept, holding: [a])
        if debugging {
            let misses = rays.indices.flatMap { view in rays[view].indices.compactMap { led in rays[view][led].flatMap { ray in points[led].map { length(poses[view]!.ray(to: $0) - ray) } } } }.sorted()
            print("  final: \(misses.count) sightings, median miss \(misses[misses.count / 2]), \(misses.count { $0 > strayRay }) over stray, \(rays.indices.map { view in kept[view].count { $0 != nil } }) kept")
        }
        return (poses.map { $0! }, points)
    }
    nonisolated(unsafe) static var debugging = false
    nonisolated(unsafe) static var truth: [Pose] = []
    static func report(_ step: String, _ poses: [Pose?], _ a: Int) {
        guard debugging, !truth.isEmpty else { return }
        let parts = poses.indices.compactMap { v -> String? in
            guard let pose = poses[v] else { return nil }
            let found = pose.rotation * poses[a]!.rotation.transpose
            let real = truth[v].rotation * truth[a].rotation.transpose
            let m = found * real.transpose
            let angle = acos(max(-1, min(1, (m[0][0] + m[1][1] + m[2][2] - 1) / 2))) * 180 / .pi
            let foundCenter = poses[a]!.rotation * (pose.center - poses[a]!.center)
            let realCenter = truth[a].rotation * (truth[v].center - truth[a].center)
            let direction = v == a ? 0 : acos(max(-1, min(1, dot(normalize(foundCenter), normalize(realCenter))))) * 180 / .pi
            return String(format: "%d: turn %.1f° place %.1f°", v, angle, direction)
        }
        print("    \(step): " + parts.joined(separator: ", "))
    }

    /// Moves the cameras in `poses` other than those `held`, and each LED in `points` unless told not to, so that each
    /// LED shows up as near as it can to where each scan saw it, by Levenberg–Marquardt. Returns how far off the rays
    /// are left, summed, counting those past `looseness` for less.
    @discardableResult
    static func adjust(
        _ poses: inout [Pose?], _ points: inout [SIMD3<Double>?], rays: [[SIMD2<Double>?]], holding held: Set<Int> = [],
        movingPoints: Bool = true
    ) -> Double {
        let moving = poses.indices.filter { poses[$0] != nil && !held.contains($0) }
        let slot = Dictionary(uniqueKeysWithValues: moving.enumerated().map { ($1, $0) })
        let sightings = rays.indices.flatMap { view in
            poses[view] == nil ? [] : rays[view].indices.compactMap { led in
                rays[view][led].flatMap { ray in points[led].map { _ in (view: view, led: led, ray: ray) } }
            }
        }
        func cost(_ poses: [Pose?], _ points: [SIMD3<Double>?]) -> Double {
            sightings.reduce(0) { sum, s in
                let pose = poses[s.view]!, point = points[s.led]!
                guard pose.depth(of: point) > 1e-6 else { return .infinity }
                let miss = length(pose.ray(to: point) - s.ray)
                return sum + (miss <= looseness ? miss * miss / 2 : looseness * (miss - looseness / 2))
            }
        }
        var current = cost(poses, points)
        var damping = 1e-3
        for _ in 0..<100 where damping < 1e10 {
            let n = moving.count * 6
            var reduced = [Double](repeating: 0, count: n * n)
            var right = [Double](repeating: 0, count: n)
            var pointBlock = [simd_double3x3](repeating: simd_double3x3(), count: points.count)
            var pointGradient = [SIMD3<Double>](repeating: .zero, count: points.count)
            var links = [[(slot: Int, turn: simd_double3x3, move: simd_double3x3)]](repeating: [], count: points.count)
            func add(_ block: simd_double3x3, _ row: Int, _ column: Int) {
                for c in 0..<3 { for r in 0..<3 { reduced[(row + r) * n + column + c] += block[c][r] } }
            }
            for s in sightings {
                let pose = poses[s.view]!, point = points[s.led]!
                let seen = pose.rotation * point + pose.translation
                let miss = SIMD2(seen.x, seen.y) / seen.z - s.ray
                let weight = length(miss) <= looseness ? 1 : (looseness / length(miss)).squareRoot()
                let residual = miss * weight
                let projection = simd_double3x2(columns: (
                    SIMD2(1 / seen.z, 0), SIMD2(0, 1 / seen.z), SIMD2(-seen.x, -seen.y) / (seen.z * seen.z))) * weight
                let jTurn = projection * simd_double3x3(columns: (SIMD3(0, -seen.z, seen.y), SIMD3(seen.z, 0, -seen.x), SIMD3(-seen.y, seen.x, 0)))
                let jMove = projection
                if let k = slot[s.view] {
                    add(jTurn.transpose * jTurn, 6 * k, 6 * k)
                    add(jTurn.transpose * jMove, 6 * k, 6 * k + 3)
                    add(jMove.transpose * jTurn, 6 * k + 3, 6 * k)
                    add(jMove.transpose * jMove, 6 * k + 3, 6 * k + 3)
                    let (gTurn, gMove) = (jTurn.transpose * residual, jMove.transpose * residual)
                    for i in 0..<3 { right[6 * k + i] -= gTurn[i]; right[6 * k + 3 + i] -= gMove[i] }
                }
                guard movingPoints else { continue }
                let jPoint = projection * pose.rotation
                pointBlock[s.led] += jPoint.transpose * jPoint
                pointGradient[s.led] += jPoint.transpose * residual
                if let k = slot[s.view] { links[s.led].append((k, jTurn.transpose * jPoint, jMove.transpose * jPoint)) }
            }
            for i in 0..<n { reduced[i * n + i] += damping }
            var inverses = [simd_double3x3](repeating: simd_double3x3(), count: points.count)
            for led in points.indices where points[led] != nil && movingPoints {
                let inverse = (pointBlock[led] + simd_double3x3(diagonal: SIMD3(repeating: damping))).inverse
                inverses[led] = inverse
                for a in links[led] {
                    let (turn, move) = (a.turn * inverse, a.move * inverse)
                    let (gTurn, gMove) = (turn * pointGradient[led], move * pointGradient[led])
                    for i in 0..<3 { right[6 * a.slot + i] += gTurn[i]; right[6 * a.slot + 3 + i] += gMove[i] }
                    for b in links[led] {
                        add(-(turn * b.turn.transpose), 6 * a.slot, 6 * b.slot)
                        add(-(turn * b.move.transpose), 6 * a.slot, 6 * b.slot + 3)
                        add(-(move * b.turn.transpose), 6 * a.slot + 3, 6 * b.slot)
                        add(-(move * b.move.transpose), 6 * a.slot + 3, 6 * b.slot + 3)
                    }
                }
            }
            guard let step = solve(reduced, right) else { damping *= 10; continue }
            var (tryPoses, tryPoints) = (poses, points)
            for (k, view) in moving.enumerated() {
                tryPoses[view] = poses[view]!.moved(
                    turn: SIMD3(step[6 * k], step[6 * k + 1], step[6 * k + 2]),
                    by: SIMD3(step[6 * k + 3], step[6 * k + 4], step[6 * k + 5]))
            }
            if movingPoints {
                for led in points.indices where points[led] != nil {
                    var pull = -pointGradient[led]
                    for a in links[led] {
                        pull -= a.turn.transpose * SIMD3(step[6 * a.slot], step[6 * a.slot + 1], step[6 * a.slot + 2])
                        pull -= a.move.transpose * SIMD3(step[6 * a.slot + 3], step[6 * a.slot + 4], step[6 * a.slot + 5])
                    }
                    tryPoints[led]! += inverses[led] * pull
                }
            }
            let next = cost(tryPoses, tryPoints)
            if next < current {
                let gain = current - next
                (poses, points, current, damping) = (tryPoses, tryPoints, next, max(damping / 3, 1e-9))
                if gain < 1e-12 * max(current, 1e-12) || gain < 1e-15 { break }
            } else {
                damping *= 5
            }
        }
        return current
    }

    /// The solution of `matrix` times x = `right`, by Cholesky's method, or nil unless `matrix` is positive definite.
    static func solve(_ matrix: [Double], _ right: [Double]) -> [Double]? {
        let n = right.count
        var l = matrix
        for j in 0..<n {
            let d = l[j * n + j] - (0..<j).reduce(0) { $0 + l[j * n + $1] * l[j * n + $1] }
            guard d > 0 else { return nil }
            l[j * n + j] = d.squareRoot()
            for i in j + 1..<n {
                l[i * n + j] = (l[i * n + j] - (0..<j).reduce(0) { $0 + l[i * n + $1] * l[j * n + $1] }) / l[j * n + j]
            }
        }
        var x = right
        for i in 0..<n { x[i] = (x[i] - (0..<i).reduce(0) { $0 + l[i * n + $1] * x[$1] }) / l[i * n + i] }
        for i in (0..<n).reversed() { x[i] = (x[i] - (i + 1..<n).reduce(0) { $0 + l[$1 * n + i] * x[$1] }) / l[i * n + i] }
        return x
    }

    /// The LEDs turned upright: y up, z toward the first scan's camera and x to its right, centered on their middle.
    /// Up is the direction most nearly square to every camera's left and right, since the phone is held upright, or
    /// the cameras' average up where they all face nearly the same way.
    static func upright(_ points: [SIMD3<Double>?], poses: [Pose]) -> [SIMD3<Double>?] {
        let frames = poses.map(\.rotation.transpose)
        let sideways = eigen((0..<3).map { r in (0..<3).map { c in frames.reduce(0) { $0 + $1.columns.0[r] * $1.columns.0[c] } / Double(frames.count) } })
        let averageUp = normalize(frames.reduce(.zero) { $0 - $1.columns.1 })
        let vertical = SIMD3(sideways[0].vector[0], sideways[0].vector[1], sideways[0].vector[2])
        let across = SIMD3(sideways[2].vector[0], sideways[2].vector[1], sideways[2].vector[2])
        let up = sideways[1].value > 0.02
            ? vertical * (dot(vertical, averageUp) < 0 ? -1 : 1)
            : normalize(averageUp - dot(averageUp, across) * across)
        let known = points.compactMap { $0 }
        let middle = known.reduce(.zero, +) / Double(known.count)
        let toFirst = poses[0].center - middle
        let front = normalize(toFirst - dot(toFirst, up) * up)
        let right = cross(up, front)
        return points.map { $0.map { SIMD3(dot($0 - middle, right), dot($0 - middle, up), dot($0 - middle, front)) } }
    }
}

func outer(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> simd_double3x3 {
    simd_double3x3(columns: (a * b.x, a * b.y, a * b.z))
}
