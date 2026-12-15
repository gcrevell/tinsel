import Foundation
@testable import TinselKit

/// The light reaching a color camera in a dim room with a little sensor noise and a lamp in the corner, and the photo
/// the camera makes of it, which washes the brightest highlights out to white as a phone's camera does.
struct DarkRoom {
    /// How the camera sees an LED lit red, green or blue, with some of each spilling into the other channels.
    static let red = SIMD3(1, 0.08, 0.04), green = SIMD3(0.12, 1, 0.3), blue = SIMD3(0.03, 0.2, 1)

    let width: Int
    let height: Int
    /// How far, in pixels right and down, everything in view has moved as the camera drifted since the first photo.
    let drift: (x: Double, y: Double)
    var light: [SIMD3<Double>]

    init(width: Int = 240, height: Int = 180, seed: UInt64, drift: (x: Double, y: Double) = (0, 0)) {
        var state = seed
        let lamp = (x: Int(drift.x.rounded()), y: Int(drift.y.rounded()))
        light = (0..<width * height).map { i in
            let noise = SIMD3<Double>((0..<3).map { _ in
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return Double(state >> 60)
            })
            let isLamp = (lamp.x..<lamp.x + 30).contains(i % width) && (lamp.y..<lamp.y + 30).contains(i / width)
            return (isLamp ? SIMD3(240, 220, 170) : SIMD3(repeating: 20)) + noise
        }
        (self.width, self.height, self.drift) = (width, height, drift)
    }

    /// An LED glowing `color` at `brightness`, centered at (x, y) in pixels from the top left of the first photo and
    /// about `size` across.
    mutating func glow(at x: Double, _ y: Double, color: SIMD3<Double>, brightness: Double = 220, size: Double = 1) {
        let (x, y) = (x + drift.x, y + drift.y)
        let reach = Int(size * 4) + 1
        for row in max(Int(y) - reach, 0)...min(Int(y) + reach, height - 1) {
            for column in max(Int(x) - reach, 0)...min(Int(x) + reach, width - 1) {
                let (dx, dy) = (Double(column) + 0.5 - x, Double(row) + 0.5 - y)
                light[row * width + column] += color * brightness * exp(-(dx * dx + dy * dy) / (2 * size * size))
            }
        }
    }

    var photo: Photo {
        Photo(width: width, height: height, pixels: light.flatMap { light in
            let washed = light + SIMD3(repeating: max(0, light.max() - 255) / 2)
            return [washed.x, washed.y, washed.z].map { UInt8(min(255, $0.rounded())) }
        })
    }
}
