import simd

extension Mapping {
    /// How much, at least, of the glow a spot had lit one color it has to show in a frame of the code to be read as
    /// that color.
    static let fullness = 0.25
    /// How many times as much of that color it has to show as of either other, so that two LEDs sharing a spot, lit
    /// different colors, are read as the brighter one only when it's clearly brighter.
    static let dominance = 2.0
    /// How different a spot's red, green and blue have to look, from 0 for alike to 1 for wholly different, for any
    /// frame of its code to be read.
    static let distinct = 0.1
    /// How many pixels the camera can drift between one photo and the next.
    static let drift = 4

    /// Where each LED showed up in `photos` of the frames `code` flashes, taken in the order `FlashCode.frames` gives
    /// them, or nil where it didn't. A spot's color in each frame of the code is matched to how that spot looked lit
    /// red, green and blue, and the camera is followed as it drifts. A spot whose colors spell no LED's code is left
    /// out, and of two that spell the same LED's, like an LED and its reflection, the brighter is kept.
    public static func spots(in photos: [Photo], of code: FlashCode) -> [Spot?] {
        precondition(photos.count == 4 + code.length, "\(photos.count) photos of a scan that takes \(4 + code.length)")
        let (dark, lit) = (photos[0], Array(photos.dropFirst()))
        let (width, height) = (dark.width, dark.height)
        let glows = lit.map { glow(of: $0, since: dark) }
        let red = spots(in: glows[0], width: width, height: height)
        let shifts = shifts(of: glows, width: width, height: height, from: red)
        let solid = (0..<width * height).map { pixel in
            (0..<3).reduce(0.0) { sum, frame in
                let (x, y) = (pixel % width + shifts[frame].x, pixel / width + shifts[frame].y)
                return (0..<width).contains(x) && (0..<height).contains(y) ? sum + glows[frame][y * width + x] / 3 : sum
            }
        }
        var leds = [Spot?](repeating: nil, count: code.ledCount)
        for spot in spots(in: solid, width: width, height: height) {
            let (x, y) = (Int(spot.x * Double(height)), Int(spot.y * Double(height)))
            let colors = colors(of: lit, since: dark, at: shifts.map { (x + $0.x, y + $0.y) })
            let symbols = colors[3...].compactMap { symbol(of: $0, among: Array(colors[..<3])) }
            guard symbols.count == code.length, let led = code.led(for: symbols) else { continue }
            if leds[led].map({ $0.strength < spot.strength }) ?? true { leds[led] = spot }
        }
        return leds
    }

    /// How far each of `glows` has moved from `spots`, found in the first, followed from one to the next.
    static func shifts(of glows: [[Double]], width: Int, height: Int, from spots: [Spot]) -> [(x: Int, y: Int)] {
        let pixels = spots.map { (x: Int($0.x * Double(height)), y: Int($0.y * Double(height))) }
        let steps = (-drift...drift).flatMap { dy in (-drift...drift).map { dx in (x: dx, y: dy) } }
        var shift = (x: 0, y: 0)
        return glows.map { glow in
            let sums = summedArea(glow, width: width, height: height)
            let nearby = [shift] + steps.map { (x: shift.x + $0.x, y: shift.y + $0.y) }
            let scores = nearby.map { candidate in
                pixels.reduce(0.0) { total, pixel in
                    let (x, y) = (pixel.x + candidate.x, pixel.y + candidate.y)
                    let inside = (0..<width).contains(x) && (0..<height).contains(y)
                    return inside ? total + boxMean(sums, width: width, height: height, x: x, y: y) : total
                }
            }
            shift = nearby[scores.indices.max { scores[$0] < scores[$1] }!]
            return shift
        }
    }

    /// Which of `solid`, how a spot looked lit red, green and blue, `color` clearly is: 0, 1 or 2. `color` is split
    /// into shares of each, and it's nil unless one share is large and well ahead of the others, which it isn't where
    /// two LEDs share the spot lit different colors. It's nil too where the spot looked alike in all three, like a lamp
    /// left on.
    static func symbol(of color: SIMD3<Double>, among solid: [SIMD3<Double>]) -> Int? {
        let colors = simd_double3x3(columns: (solid[0], solid[1], solid[2]))
        let size = solid.reduce(1.0) { $0 * ($1 * $1).sum().squareRoot() }
        guard abs(colors.determinant) >= distinct * size else { return nil }
        let shares = colors.inverse * color
        guard let best = (0..<3).max(by: { shares[$0] < shares[$1] }), shares[best] >= fullness,
            (0..<3).allSatisfy({ $0 == best || abs(shares[$0]) * dominance <= shares[best] })
        else { return nil }
        return best
    }
}
