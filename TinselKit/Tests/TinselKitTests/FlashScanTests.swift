import Foundation
import Testing
@testable import TinselKit

struct FlashScanTests {
    /// An LED, or a reflection of it, where the camera sees it in the first photo.
    struct Glint {
        var led: Int
        var x: Double
        var y: Double
        var brightness = 220.0
    }

    /// How the camera sees an LED's red, green and blue: green brightest and blue dimmest.
    static let camera = [DarkRoom.red * 0.9, DarkRoom.green * 1.4, DarkRoom.blue * 0.7]
    /// How far everything in view has moved by each photo, as the camera drifts in someone's hand.
    static let drift = [
        (0, 0), (1.4, -0.6), (2.9, -1.3), (3.2, 0.4), (5.6, 1.7), (7.1, 3), (6, 4.6), (8.3, 6.2), (9.9, 5.1),
        (11.2, 7.4), (12.6, 9), (13.1, 10.4),
    ]

    /// `count` LEDs about 9 pixels apart across and 12 down, each up to 2 pixels off the grid.
    static func tree(_ count: Int) -> [Glint] {
        var state: UInt64 = 7
        func jitter() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53) * 4 - 2
        }
        return (0..<count).map { led in
            Glint(led: led, x: 40 + Double(led % 20) * 9 + jitter(), y: 40 + Double(led / 20) * 12 + jitter())
        }
    }

    /// What a scan of 200 LEDs finds in the photos the camera takes of `glints` as the LEDs flash their code.
    func scan(_ glints: [Glint], drift: [(x: Double, y: Double)] = []) -> [Spot?] {
        let code = FlashCode(ledCount: 200)
        let photos = code.frames(level: 100).enumerated().map { photo, frame in
            var room = DarkRoom(seed: UInt64(photo) + 1, drift: photo < drift.count ? drift[photo] : (0, 0))
            for glint in glints {
                let levels = frame[glint.led * 3..<glint.led * 3 + 3].map { Double($0) / 100 }
                let color = zip(Self.camera, levels).reduce(SIMD3<Double>.zero) { $0 + $1.0 * $1.1 }
                room.glow(at: glint.x, glint.y, color: color, brightness: glint.brightness)
            }
            return room.photo
        }
        return Mapping.spots(in: photos, of: code)
    }

    /// The LEDs of `glints` the scan didn't find within `distance` pixels of them, once moved by `offset`.
    func unfound(
        _ glints: [Glint], in spots: [Spot?], offset: (x: Double, y: Double) = (0, 0), within distance: Double = 0.5
    ) -> [Int] {
        glints.filter { glint in
            guard let spot = spots[glint.led] else { return true }
            return hypot(spot.x * 180 - glint.x - offset.x, spot.y * 180 - glint.y - offset.y) >= distance
        }.map(\.led)
    }

    @Test func findsEveryLEDFromOnePhotoOfEachFrame() {
        let tree = Self.tree(200)
        let spots = scan(tree)
        #expect(spots.count == 200)
        #expect(unfound(tree, in: spots) == [])
    }

    @Test func followsTheCameraAsItDrifts() {
        let tree = Self.tree(200)
        #expect(unfound(tree, in: scan(tree, drift: Self.drift), offset: Self.drift[1], within: 1) == [])
    }

    @Test func readsLEDsTheGlareWashesOut() {
        let tree = Self.tree(200).map { Glint(led: $0.led, x: $0.x, y: $0.y, brightness: 1000) }
        #expect(unfound(tree, in: scan(tree), within: 1) == [])
    }

    @Test func keepsAnLEDOverItsReflection() {
        let tree = Self.tree(200)
        let reflection = Glint(led: 57, x: 200, y: 168, brightness: 150)
        #expect(unfound(tree, in: scan(tree + [reflection])) == [])
        #expect(unfound([reflection], in: scan(tree.filter { $0.led != 57 } + [reflection])) == [])
    }

    @Test func namesTheBrighterOfTwoLEDsInOneSpotOnlyWhenItsClearlyBrighter() {
        var tree = Self.tree(200)
        for led in 0..<100 {
            (tree[199 - led].x, tree[199 - led].y) = (tree[led].x + 0.4, tree[led].y)
            tree[199 - led].brightness = 220 * (0.25 + 0.75 * Double(led) / 99)
        }
        let spots = scan(tree)
        #expect(unfound(tree.filter { spots[$0.led] != nil }, in: spots, within: 1) == [])
        #expect((0...13).allSatisfy { spots[$0] != nil })
        #expect((60..<140).allSatisfy { spots[$0] == nil })
    }

    @Test func findsNoLEDWhereNoneIsInView() {
        #expect(scan([], drift: Self.drift).allSatisfy { $0 == nil })
    }

    @Test func readsAColorOnlyWhenItOutshinesTheOthers() {
        let (red, green, blue) = (SIMD3<Double>(300, 20, 0), SIMD3<Double>(0, 280, 60), SIMD3<Double>(0, 50, 290))
        #expect(Mapping.symbol(of: red * 0.9, among: [red, green, blue]) == 0)
        #expect(Mapping.symbol(of: green * 0.7 + blue * 0.3, among: [red, green, blue]) == 1)
        #expect(Mapping.symbol(of: green * 0.6 + blue * 0.4, among: [red, green, blue]) == nil)
        #expect(Mapping.symbol(of: blue * 0.2, among: [red, green, blue]) == nil)
        #expect(Mapping.symbol(of: red, among: [red, red * 1.1, red * 0.9 + SIMD3(0, 1, 1)]) == nil)
    }
}
