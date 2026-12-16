import Foundation
import Testing
import simd
@testable import TinselKit

struct MappingTests {
    let wires = [250, 150]
    let front = frontHalfTree(ledCount: 400)
    let whole = spiralTree(ledCount: 400)

    /// Scans of the front half of the tree, the first from straight in front, each from a little nearer or farther
    /// and a little higher or lower than the last, with the phone held a little crooked.
    func scans(of tree: [SIMD3<Double>], from angles: [Double], strays: Double = 0.01, downError: Double? = 0.01) -> [MappingView] {
        angles.enumerated().map { n, angle in
            let step = Double(n % 3) - 1
            let pose = standing(at: angle, distance: 2.5 + 0.2 * step, height: 1.1 - 0.15 * step, aim: SIMD3(0.05 * step, 1, 0), roll: 2 * step)
            return scan(of: tree, Shot(pose: pose, strays: strays, downError: downError), seed: UInt64(n + 1))
        }
    }

    /// The LEDs at least two of `views` found, leaving out strays.
    func seenTwice(_ views: [MappingView]) -> [Int] {
        let kept = views.map { Mapping.droppingStrays(from: $0, wires: wires) }
        return (0..<400).filter { led in kept.count { $0.spots[led] != nil } >= 2 }
    }

    @Test func mapsATreeFromScansAcrossItsFront() throws {
        let views = scans(of: front, from: [0, -35, 30])
        let layout = try Mapping.layout(from: views, wires: wires)
        let errors = errors(layout.points, front)
        #expect(!layout.isFlat)
        #expect(seenTwice(views).allSatisfy { errors[$0] < 0.05 })
        #expect(errors.max()! < 0.2)
        #expect(worstError(layout.points, front.map { $0 * SIMD3(-1, 1, 1) }) > 0.5)
        #expect(worstError(layout.points, front.map { $0 * SIMD3(1, 1, -1) }) > 0.5)
    }

    @Test func standsTheTreeUprightWithoutKnowingWhichWayIsDown() throws {
        let views = scans(of: front, from: [0, -35, 30], downError: nil)
        let errors = errors(try Mapping.layout(from: views, wires: wires).points, front)
        #expect(seenTwice(views).allSatisfy { errors[$0] < 0.1 })
    }

    @Test func mapsATreeFromTwoScans() throws {
        let views = scans(of: front, from: [0, 25])
        let layout = try Mapping.layout(from: views, wires: wires)
        let errors = errors(layout.points, front)
        #expect(!layout.isFlat)
        #expect(seenTwice(views).allSatisfy { errors[$0] < 0.15 })
        #expect(errors.max()! < 0.4)
    }

    @Test func mapsATreeFromAllAround() throws {
        let layout = try Mapping.layout(from: scans(of: whole, from: [0, 60, 120, 180, 240, 300]), wires: wires)
        #expect(worstError(layout.points, whole) < 0.1)
        #expect(worstError(layout.points, whole.map { $0 * SIMD3(-1, 1, 1) }) > 0.5)
    }

    @Test func makesAFlatLayoutFromOneScan() throws {
        let view = scan(of: front, Shot(pose: standing(at: 0, distance: 2.5, height: 1.1), strays: 0, downError: 0))
        let layout = try Mapping.layout(from: [view], wires: wires)
        #expect(layout.isFlat)
        #expect(layout.points.allSatisfy { $0.z == 0 })
        let seen = view.spots.indices.filter { view.spots[$0] != nil }
        let (xs, ys) = (seen.map { view.spots[$0]!.x }, seen.map { view.spots[$0]!.y })
        let (width, height) = (xs.max()! - xs.min()!, ys.max()! - ys.min()!)
        for led in seen {
            let spot = view.spots[led]!
            #expect(abs(layout.points[led].y - (ys.max()! - spot.y) / height) < 1e-9)
            #expect(abs(layout.points[led].x - (spot.x - (xs.max()! + xs.min()!) / 2) / (max(width, 0) / 2)) < 1e-9)
        }
    }

    @Test func standsAFlatLayoutUprightWhenThePhoneIsHeldCrooked() throws {
        let views = [0.0, 8].map { roll in
            scan(of: front, Shot(pose: standing(at: 0, distance: 3, height: 1.1, roll: roll), noise: 0, strays: 0, downError: 0))
        }
        let (level, crooked) = (try Mapping.layout(from: [views[0]], wires: wires), try Mapping.layout(from: [views[1]], wires: wires))
        #expect(zip(level.points, crooked.points).allSatisfy { abs($0.x - $1.x) < 1e-9 && abs($0.y - $1.y) < 1e-9 })
    }

    @Test func makesAFlatLayoutFromScansTakenFromOneSpot() throws {
        let views = [SIMD3(0.0, 1, 0), SIMD3(0.3, 1.2, 0)].enumerated().map { n, aim in
            scan(of: front, Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: aim, roll: 4 * Double(n))), seed: UInt64(n + 1))
        }
        let layout = try Mapping.layout(from: views, wires: wires)
        #expect(layout.isFlat)
        let alone = try Mapping.layout(from: [views[0]], wires: wires)
        let both = layout.points.indices.filter { views[0].spots[$0] != nil }
        #expect(both.allSatisfy { abs(layout.points[$0].x - alone.points[$0].x) < 0.05 && abs(layout.points[$0].y - alone.points[$0].y) < 0.05 })
    }

    @Test func placesAnLEDOneScanSawOnItsRay() throws {
        var views = scans(of: front, from: [0, -35, 30])
        let led = try #require((100..<200).first { led in views.allSatisfy { $0.spots[led] != nil } })
        (views[1].spots[led], views[2].spots[led]) = (nil, nil)
        #expect(errors(try Mapping.layout(from: views, wires: wires).points, front)[led] < 0.05)
    }

    @Test func placesMissingLEDsAlongTheirOwnWire() throws {
        var views = scans(of: front, from: [0, -35, 30])
        for i in 245..<255 { for n in views.indices { views[n].spots[i] = nil } }
        let points = try Mapping.layout(from: views, wires: wires).points
        #expect(points[245..<250].allSatisfy { $0 == points[244] })
        #expect(points[250..<255].allSatisfy { $0 == points[255] })
    }

    @Test func treatsSpotsFarFromBothNeighborsAsNotFound() throws {
        var strays = scans(of: front, from: [0, -35, 30])
        var missing = strays
        for (n, i) in [0, 37, 120, 249, 250, 399].enumerated() {
            strays[n % 3].spots[i] = Spot(x: 0.02, y: 0.98, strength: 3)
            missing[n % 3].spots[i] = nil
        }
        #expect(try Mapping.layout(from: strays, wires: wires).points == Mapping.layout(from: missing, wires: wires).points)
    }

    @Test func keepsEverySpotOnTheWire() {
        for view in scans(of: whole, from: [0, 90, 180, 270], strays: 0) + scans(of: front, from: [-60, 0, 60], strays: 0) {
            #expect(Mapping.droppingStrays(from: view, wires: wires).spots == view.spots)
        }
    }

    @Test func saysWhichScanSawEachLEDMostClearly() {
        var views = scans(of: front, from: [0, -35])
        let seen = (0..<400).filter { led in views.allSatisfy { $0.spots[led] != nil } }
        views[1].spots[seen[1]]?.strength = 2
        (views[0].spots[seen[2]], views[1].spots[seen[2]]) = (nil, nil)
        views[1].spots[seen[3]] = Spot(x: 0.5, y: 0.02, strength: 3)
        let clearest = Mapping.clearestScans(of: views, wires: wires)
        #expect(seen[..<5].map { clearest[$0] } == [0, 1, nil, 0, 0])
    }

    @Test func needsAScan() {
        #expect(throws: LightError("Scan the tree at least once to map it")) {
            try Mapping.layout(from: [], wires: wires)
        }
    }

    @Test func namesALightNoScanFound() {
        var views = scans(of: front, from: [0, -35, 30])
        for i in 250..<400 { for n in views.indices { views[n].spots[i] = nil } }
        #expect(throws: LightError("No scan found any LEDs on light 2 of 2. Scan again in a darker room, with the whole light in view.")) {
            try Mapping.layout(from: views, wires: wires)
        }
    }

    @Test func leavesOutAScanThatSharesTooFewLEDs() throws {
        var views = scans(of: front, from: [0, -35, 30])
        for i in 10..<400 { views[2].spots[i] = nil }
        let layout = try Mapping.layout(from: views, wires: wires)
        #expect(layout.leftOut == [2])
        #expect(try layout.points == Mapping.layout(from: Array(views[..<2]), wires: wires).points)
    }

    @Test func leavesOutAScanThatDoesntLineUp() throws {
        var views = scans(of: front, from: [0, -35, 30])
        views[2].spots = views[2].spots.map { $0.map { Spot(x: 2 * views[2].center - $0.x, y: $0.y) } }
        let layout = try Mapping.layout(from: views, wires: wires)
        #expect(layout.leftOut == [2])
        #expect(!layout.seenBy.contains(2))
        #expect(try layout.points == Mapping.layout(from: Array(views[..<2]), wires: wires).points)
    }

    @Test func leavesOutAFlatScanThatSharesTooFewLEDsWithTheFirst() throws {
        var views = [SIMD3(0.0, 1, 0), SIMD3(0.3, 1.2, 0)].map { scan(of: front, Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: $0))) }
        for i in 10..<400 { views[1].spots[i] = nil }
        let layout = try Mapping.layout(from: views, wires: wires)
        #expect(layout.isFlat)
        #expect(layout.leftOut == [1])
        #expect(try layout.points == Mapping.layout(from: [views[0]], wires: wires).points)
    }
}
