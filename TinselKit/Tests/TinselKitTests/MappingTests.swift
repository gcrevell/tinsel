import Foundation
import Testing
import simd
@testable import TinselKit

struct MappingTests {
    let wires = [250, 150]
    var tree: [SIMD3<Double>] { spiralTree(ledCount: wires.reduce(0, +)) }

    @Test func mapsATreeFromFourSides() throws {
        let views = Side.allCases.enumerated().map { n, side in
            photo(of: tree, from: side, distance: [4, 4.4, 3.7, 4.2][n], lift: [0, 0.1, -0.1, 0.05][n],
                  miss: [0, 0.05, -0.04, 0.03][n], hideFarSide: true)
        }
        let layout = try Mapping.layout(from: views, wires: wires)
        #expect(worstError(layout, tree) < 0.12)
        #expect(worstError(layout, tree.map { $0 * SIMD3(-1, 1, 1) }) > 0.5)
    }

    @Test func mapsATreeFromTwoSides() throws {
        let views = [Side.front, .right].map { photo(of: tree, from: $0, distance: 4, lift: 0, miss: 0, hideFarSide: false) }
        #expect(worstError(try Mapping.layout(from: views, wires: wires), tree) < 0.12)
    }

    @Test func placesMissingLEDsAlongTheirOwnWire() throws {
        var views = [Side.front, .right].map { photo(of: tree, from: $0, distance: 4, lift: 0, miss: 0, hideFarSide: false) }
        for i in 245..<255 { views[0].spots[i] = nil; views[1].spots[i] = nil }
        let layout = try Mapping.layout(from: views, wires: wires)
        #expect(layout[245..<250].allSatisfy { $0 == layout[244] })
        #expect(layout[250..<255].allSatisfy { $0 == layout[255] })
    }

    @Test func treatsSpotsFarFromBothNeighborsAsNotFound() throws {
        var strays = [Side.front, .right].map { photo(of: tree, from: $0, distance: 4, lift: 0, miss: 0, hideFarSide: true) }
        var missing = strays
        for (n, i) in [0, 37, 120, 249, 250, 399].enumerated() {
            strays[n % 2].spots[i] = Spot(x: 0.02, y: 0.98, strength: 3)
            missing[n % 2].spots[i] = nil
        }
        #expect(try Mapping.layout(from: strays, wires: wires) == Mapping.layout(from: missing, wires: wires))
    }

    @Test func keepsEverySpotOnTheWire() {
        for side in Side.allCases {
            let view = photo(of: tree, from: side, distance: 4, lift: 0, miss: 0, hideFarSide: true)
            #expect(Mapping.droppingStrays(from: view, wires: wires).spots == view.spots)
        }
    }

    @Test func saysWhichSideSawEachLEDMostClearly() {
        var views = [Side.front, .right].map { photo(of: tree, from: $0, distance: 4, lift: 0, miss: 0, hideFarSide: false) }
        views[1].spots[1]?.strength = 2
        (views[0].spots[2], views[1].spots[2]) = (nil, nil)
        views[1].spots[3] = Spot(x: 0.5, y: 0.02, strength: 3)
        #expect(Array(Mapping.clearestSides(of: views, wires: wires)[..<5]) == [.front, .right, nil, .front, .front])
    }

    @Test func needsTwoSides() {
        let views = [photo(of: tree, from: .front, distance: 4, lift: 0, miss: 0, hideFarSide: false)]
        #expect(throws: LightError("Map at least two sides of the tree")) {
            try Mapping.layout(from: views, wires: wires)
        }
    }

    @Test func namesALightNoPhotoFound() {
        var views = [Side.front, .right].map { photo(of: tree, from: $0, distance: 4, lift: 0, miss: 0, hideFarSide: false) }
        for i in 250..<400 { views[1].spots[i] = nil }
        #expect(throws: LightError("No LEDs on light 2 of 2 were found from the left or right. Map again in a darker room, with the whole light in view.")) {
            try Mapping.layout(from: views, wires: wires)
        }
    }

    @Test func refusesASideThatSharesTooFewLEDs() {
        var views = [Side.front, .right].map { photo(of: tree, from: $0, distance: 4, lift: 0, miss: 0, hideFarSide: false) }
        for i in 2..<400 { views[1].spots[i] = nil }
        #expect(throws: LightError("The right photos found only 2 of the LEDs found from other sides. Map that side again with the whole tree in view.")) {
            try Mapping.layout(from: views, wires: wires)
        }
    }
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

/// A pinhole photo from `distance` meters, aimed `miss` meters to the right of the trunk.
func photo(of tree: [SIMD3<Double>], from side: Side, distance: Double, lift: Double, miss: Double, hideFarSide: Bool) -> MappingView {
    let angle = Double(side.rawValue) * .pi / 180
    let toCamera = SIMD3(sin(angle), 0, cos(angle))
    let camera = SIMD3(0, 1 + lift, 0) + distance * toCamera
    let forward = normalize(SIMD3(0, 1, 0) - camera)
    let right = normalize(cross(forward, SIMD3(0, 1, 0)))
    let up = cross(right, forward)
    let center = 0.28
    let spots: [Spot?] = tree.map { point in
        let flat = SIMD3(point.x, 0, point.z)
        if hideFarSide && length(flat) > 0.1 && dot(normalize(flat), toCamera) < -0.4 { return nil }
        let seen = point - camera - miss * right
        let depth = dot(seen, forward)
        return Spot(x: center + 1.5 * dot(seen, right) / depth, y: 0.5 - 1.5 * dot(seen, up) / depth)
    }
    return MappingView(side: side, center: center, spots: spots)
}

/// The largest difference on any axis between a layout and the tree it maps, with both scaled the way layouts are.
func worstError(_ layout: [Layout.Point], _ tree: [SIMD3<Double>]) -> Double {
    func scaled(_ values: [Double], _ low: Double, _ high: Double) -> [Double] {
        let (min, max) = (values.min()!, values.max()!)
        return values.map { low + ($0 - min) / (max - min) * (high - low) }
    }
    let truth = zip(zip(scaled(tree.map(\.x), -1, 1), scaled(tree.map(\.y), 0, 1)), scaled(tree.map(\.z), -1, 1))
    return zip(layout, truth).map { point, true_ in
        max(abs(point.x - true_.0.0), abs(point.y - true_.0.1), abs(point.z - true_.1))
    }.max()!
}
