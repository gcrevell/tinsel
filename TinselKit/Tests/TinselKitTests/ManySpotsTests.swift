import Foundation
import Testing
@testable import TinselKit

struct ManySpotsTests {
    let dark = DarkRoom(seed: 1).photo

    /// LEDs about 18 pixels apart on a grid, each a little off it, in turn red, green and blue.
    func scattered(_ count: Int) -> [(x: Double, y: Double, color: SIMD3<Double>)] {
        var state: UInt64 = 7
        func jitter() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53) * 6 - 3
        }
        let colors = [DarkRoom.red, DarkRoom.green, DarkRoom.blue]
        return (0..<count).map { i in (40 + Double(i % 10) * 18 + jitter(), 40 + Double(i / 10) * 18 + jitter(), colors[i % 3]) }
    }

    func spots(in room: DarkRoom) -> [Spot] {
        Mapping.spots(in: Mapping.glow(of: room.photo, since: dark), width: room.width, height: room.height)
    }

    @Test func findsEachOfManyLEDsLitAtOnceToWithinHalfAPixel() {
        let leds = scattered(40)
        var room = DarkRoom(seed: 2)
        for led in leds { room.glow(at: led.x, led.y, color: led.color) }
        let spots = spots(in: room)
        #expect(spots.count == 40)
        for led in leds {
            #expect(spots.contains { hypot($0.x * 180 - led.x, $0.y * 180 - led.y) < 0.5 }, "LED at \(led.x), \(led.y)")
        }
    }

    @Test func tellsApartLEDsThreePixelsApart() {
        var room = DarkRoom(seed: 2)
        room.glow(at: 100.5, 90.5, color: DarkRoom.red, size: 0.8)
        room.glow(at: 103.5, 90.5, color: DarkRoom.green, size: 0.8)
        let spots = spots(in: room).sorted { $0.x < $1.x }
        #expect(spots.count == 2)
        #expect(abs(spots[0].x * 180 - 100.5) < 1 && abs(spots[1].x * 180 - 103.5) < 1)
    }

    @Test func centersASpotTheGlareHasFlattened() throws {
        var room = DarkRoom(seed: 2)
        room.glow(at: 120.3, 90.8, color: DarkRoom.green, brightness: 2500, size: 1.5)
        let spots = spots(in: room)
        let spot = try #require(spots.first)
        #expect(spots.count == 1)
        #expect(hypot(spot.x * 180 - 120.3, spot.y * 180 - 90.8) < 1)
    }

    @Test func findsNothingWhenNoLEDGlows() {
        #expect(spots(in: DarkRoom(seed: 2)).isEmpty)
    }

    @Test(arguments: [DarkRoom.red, DarkRoom.green, DarkRoom.blue])
    func readsAnLEDsColorEvenWhereGlareTurnsItsMiddleWhite(_ shade: SIMD3<Double>) {
        var room = DarkRoom(seed: 2)
        room.glow(at: 120.5, 90.5, color: shade, brightness: 1500, size: 1.2)
        let photo = room.photo
        #expect(photo.pixels[(90 * 240 + 120) * 3..<(90 * 240 + 120) * 3 + 3].allSatisfy { $0 == 255 })
        let color = Mapping.colors(of: [photo], since: dark, at: [(120, 90)])[0]
        let strongest = [color.x, color.y, color.z].indices.max { color[$0] < color[$1] }!
        #expect(strongest == [shade.x, shade.y, shade.z].indices.max { shade[$0] < shade[$1] }!)
        #expect(color.sum() < color[strongest] * 1.5)
    }

    @Test func keepsGreenAndBlueApartWhereGlareWashesThemOut() {
        func color(_ shade: SIMD3<Double>) -> SIMD3<Double> {
            var room = DarkRoom(seed: 2)
            room.glow(at: 120.5, 90.5, color: shade, brightness: 1500)
            return Mapping.colors(of: [room.photo], since: dark, at: [(120, 90)])[0]
        }
        let (green, blue) = (color(DarkRoom.green), color(DarkRoom.blue))
        #expect((green * blue).sum() / ((green * green).sum() * (blue * blue).sum()).squareRoot() < 0.5)
    }

    @Test func readsTwoLEDsInOneSpotAsAMixOfTheirColors() {
        var room = DarkRoom(seed: 2)
        room.glow(at: 120.5, 90.5, color: DarkRoom.red)
        room.glow(at: 120.5, 90.5, color: DarkRoom.green)
        let color = Mapping.colors(of: [room.photo], since: dark, at: [(120, 90)])[0]
        #expect(abs(color.x - color.y) < 0.3 * color.x)
        #expect(color.z < 0.3 * color.x)
    }

    @Test func sumsTheSamePixelsInEveryPhotoSoTheirColorsCompare() {
        func photo(brightness: Double) -> Photo {
            var room = DarkRoom(seed: 2)
            room.glow(at: 120.5, 90.5, color: DarkRoom.red, brightness: brightness)
            return room.photo
        }
        let (dim, glaring) = (photo(brightness: 200), photo(brightness: 300))
        #expect(glaring.pixels[(90 * 240 + 120) * 3] == 255)
        let colors = Mapping.colors(of: [dim, glaring], since: dark, at: [(120, 90), (120, 90)])
        #expect(abs(colors[1].x / colors[0].x - 1.5) < 0.1)
    }
}
