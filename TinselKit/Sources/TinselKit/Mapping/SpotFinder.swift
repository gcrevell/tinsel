/// A grayscale photo: one byte of brightness per pixel, row by row from the top left.
public struct LumaImage: Sendable {
    public var width: Int
    public var height: Int
    public var pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height, "\(pixels.count) pixels for a \(width)×\(height) image")
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// A camera's luma plane, with rows `bytesPerRow` apart, averaged over squares `shrink` pixels across so it's
    /// quicker to search. Pixels left over at the right and bottom edges are dropped.
    public init(plane: UnsafeRawBufferPointer, width: Int, height: Int, bytesPerRow: Int, shrink: Int) {
        precondition(shrink > 0, "A photo can't shrink by \(shrink)")
        let (columns, rows) = (width / shrink, height / shrink)
        var pixels = [UInt8](repeating: 0, count: columns * rows)
        for row in 0..<rows {
            for column in 0..<columns {
                var sum = 0
                for y in row * shrink..<(row + 1) * shrink {
                    for x in column * shrink..<(column + 1) * shrink { sum += Int(plane[y * bytesPerRow + x]) }
                }
                pixels[row * columns + column] = UInt8(sum / (shrink * shrink))
            }
        }
        self.init(width: columns, height: rows, pixels: pixels)
    }
}

extension Mapping {
    /// How much brighter, out of 255, the lit LED has to make a spot before it counts as found.
    static let minimumGlow = 30.0

    /// The lit LED in `lit`: the spot that got brightest since `dark`, a photo of the same view with every LED off.
    public static func spot(lit: LumaImage, dark: LumaImage) -> Spot? {
        precondition(lit.width == dark.width && lit.height == dark.height, "The photos are different sizes")
        let (width, height) = (lit.width, lit.height)
        guard width > 0, height > 0 else { return nil }
        let glow = zip(lit.pixels, dark.pixels).map { Double($0 > $1 ? $0 - $1 : 0) }
        let radius = max(1, height / 200)
        let sums = summedArea(glow, width: width, height: height)
        func boxMean(_ x: Int, _ y: Int) -> Double {
            let (x0, y0) = (max(x - radius, 0), max(y - radius, 0))
            let (x1, y1) = (min(x + radius + 1, width), min(y + radius + 1, height))
            let sum = sums[y1 * (width + 1) + x1] - sums[y0 * (width + 1) + x1] - sums[y1 * (width + 1) + x0]
                + sums[y0 * (width + 1) + x0]
            return sum / Double((x1 - x0) * (y1 - y0))
        }
        var (peak, peakX, peakY) = (0.0, 0, 0)
        for y in 0..<height {
            for x in 0..<width {
                let mean = boxMean(x, y)
                if mean > peak { (peak, peakX, peakY) = (mean, x, y) }
            }
        }
        guard peak >= minimumGlow else { return nil }
        let reach = radius * 4
        var (total, sumX, sumY) = (0.0, 0.0, 0.0)
        for y in max(peakY - reach, 0)..<min(peakY + reach + 1, height) {
            for x in max(peakX - reach, 0)..<min(peakX + reach + 1, width) {
                let weight = max(0, glow[y * width + x] - peak / 2)
                (total, sumX, sumY) = (total + weight, sumX + weight * (Double(x) + 0.5), sumY + weight * (Double(y) + 0.5))
            }
        }
        guard total > 0 else { return nil }
        let size = Double(height)
        return Spot(x: sumX / total / size, y: sumY / total / size, strength: peak / 255)
    }

    private static func summedArea(_ values: [Double], width: Int, height: Int) -> [Double] {
        var sums = [Double](repeating: 0, count: (width + 1) * (height + 1))
        for y in 0..<height {
            var row = 0.0
            for x in 0..<width {
                row += values[y * width + x]
                sums[(y + 1) * (width + 1) + x + 1] = sums[y * (width + 1) + x + 1] + row
            }
        }
        return sums
    }
}
