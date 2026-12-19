import Foundation
import Testing
@testable import TinselKit

struct SpotFinderTests {
    let width = 320, height = 240

    /// A dim room with a little sensor noise and a lamp in the corner.
    func room(seed: UInt64) -> [Double] {
        var state = seed
        return (0..<width * height).map { i in
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(state >> 60)
            let (x, y) = (i % width, i / width)
            return (x < 30 && y < 30 ? 240 : 20) + noise
        }
    }

    func glow(at x: Double, _ y: Double, brightness: Double, size: Double = 2.5) -> [Double] {
        (0..<width * height).map { i in
            let (dx, dy) = (Double(i % width) + 0.5 - x, Double(i / width) + 0.5 - y)
            return brightness * exp(-(dx * dx + dy * dy) / (2 * size * size))
        }
    }

    func image(_ layers: [Double]...) -> LumaImage {
        let pixels = (0..<width * height).map { i in UInt8(min(255, layers.reduce(0) { $0 + $1[i] }.rounded())) }
        return LumaImage(width: width, height: height, pixels: pixels)
    }

    @Test func findsTheLitLEDToWithinAPixel() throws {
        let dark = image(room(seed: 1))
        let lit = image(room(seed: 2), glow(at: 201.3, 77.8, brightness: 180))
        let spot = try #require(Mapping.spot(lit: lit, dark: dark))
        #expect(abs(spot.x * Double(height) - 201.3) < 0.5)
        #expect(abs(spot.y * Double(height) - 77.8) < 0.5)
        #expect(spot.strength > 0.3)
    }

    @Test func dimLEDsCountForLess() throws {
        let dark = image(room(seed: 1))
        let bright = try #require(Mapping.spot(lit: image(room(seed: 2), glow(at: 100, 100, brightness: 200)), dark: dark))
        let dim = try #require(Mapping.spot(lit: image(room(seed: 2), glow(at: 100, 100, brightness: 60)), dark: dark))
        #expect(dim.strength < bright.strength / 2)
    }

    @Test func findsNothingWhenNoLEDGlows() {
        #expect(Mapping.spot(lit: image(room(seed: 2)), dark: image(room(seed: 1))) == nil)
    }

    @Test func ignoresLightsThatWereAlreadyOn() throws {
        let lamp = glow(at: 60, 200, brightness: 250, size: 6)
        let spot = try #require(Mapping.spot(lit: image(room(seed: 2), lamp, glow(at: 250, 40, brightness: 120)), dark: image(room(seed: 1), lamp)))
        #expect(abs(spot.x * Double(height) - 250) < 0.5)
    }

    @Test func shrinksACameraPlaneSkippingEachRowsPadding() {
        let plane: [UInt8] = [
            10, 20, 30, 40, 0, 99,
            30, 40, 50, 60, 0, 99,
            1, 1, 255, 255, 7, 99,
            3, 3, 255, 255, 7, 99,
        ]
        let image = plane.withUnsafeBytes { LumaImage(plane: $0, width: 5, height: 4, bytesPerRow: 6, shrink: 2) }
        #expect((image.width, image.height) == (2, 2))
        #expect(image.pixels == [25, 45, 2, 255])
    }
}
