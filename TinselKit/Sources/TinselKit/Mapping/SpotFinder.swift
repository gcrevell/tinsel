/// A color photo: a red, a green and a blue byte for each pixel, row by row from the top left.
public struct Photo: Sendable {
    public var width: Int
    public var height: Int
    public var pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height * 3, "\(pixels.count) bytes for a \(width)×\(height) photo")
        self.width = width
        self.height = height
        self.pixels = pixels
    }
}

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

    /// How far, in pixels, an LED's spot reaches from its center. Two LEDs closer than this run together.
    static let spotRadius = 2
    /// How bright a channel is when the camera has clipped it.
    static let glare = 250.0

    /// How much each pixel of `photo` brightened since `dark`, a photo of the same view with every LED off, out of 255
    /// and averaged over red, green and blue.
    static func glow(of photo: Photo, since dark: Photo) -> [Double] {
        precondition(photo.width == dark.width && photo.height == dark.height, "The photos are different sizes")
        return (0..<photo.width * photo.height).map { pixel in
            (pixel * 3..<pixel * 3 + 3).reduce(0) { sum, i in
                sum + Double(photo.pixels[i] > dark.pixels[i] ? photo.pixels[i] - dark.pixels[i] : 0)
            } / 3
        }
    }

    /// Every spot in `glow` brighter than `minimumGlow` and brighter than the glow around it, so that each of many
    /// LEDs lit at once is found. A pixel counts with its neighbors, which centers a spot the glare has flattened.
    static func spots(in glow: [Double], width: Int, height: Int) -> [Spot] {
        let sums = summedArea(glow, width: width, height: height)
        let smooth = (0..<width * height).map { pixel in
            boxMean(sums, width: width, height: height, x: pixel % width, y: pixel / width)
        }
        let rank = zip(glow, smooth).map(+)
        var spots: [Spot] = []
        for y in 0..<height {
            for x in 0..<width where smooth[y * width + x] >= minimumGlow {
                let peak = smooth[y * width + x]
                let (rows, columns) = (around(y, height), around(x, width))
                let isBrightest = rows.allSatisfy { row in
                    columns.allSatisfy { column in
                        let (other, own) = (rank[row * width + column], rank[y * width + x])
                        return other < own || (other == own && (row, column) >= (y, x))
                    }
                }
                guard isBrightest else { continue }
                var (total, sumX, sumY) = (0.0, 0.0, 0.0)
                for row in rows {
                    for column in columns {
                        let weight = max(0, glow[row * width + column] - peak / 2)
                        total += weight
                        (sumX, sumY) = (sumX + weight * (Double(column) + 0.5), sumY + weight * (Double(row) + 0.5))
                    }
                }
                let size = Double(height)
                spots.append(Spot(x: sumX / total / size, y: sumY / total / size, strength: peak / 255))
            }
        }
        return spots
    }

    /// How much more the pixels within `spotRadius` of a spot brightened since `dark` in red, green and blue than in
    /// their least brightened channel, summed, in each of `photos`, where the spot is at that photo's point. Each
    /// photo sums the same pixels around its point, leaving out any that a photo's glare washed toward white, so that
    /// how much of each color the spot showed can be compared from one photo to the next.
    static func colors(of photos: [Photo], since dark: Photo, at points: [(x: Int, y: Int)]) -> [SIMD3<Double>] {
        let (width, height) = (dark.width, dark.height)
        let reach = -spotRadius...spotRadius
        var sums = [SIMD3<Double>](repeating: .zero, count: photos.count)
        for (dx, dy) in reach.flatMap({ dy in reach.map { dx in (dx, dy) } }) {
            let pixels = points.map { (x: $0.x + dx, y: $0.y + dy) }
            guard pixels.allSatisfy({ (0..<width).contains($0.x) && (0..<height).contains($0.y) }) else { continue }
            let lit = zip(photos, pixels).map { photo, pixel in rgb(photo, (pixel.y * width + pixel.x) * 3) }
            guard lit.allSatisfy({ $0.max() < glare }) else { continue }
            for (photo, pixel) in pixels.enumerated() {
                let brightened = pointwiseMax(lit[photo] - rgb(dark, (pixel.y * width + pixel.x) * 3), .zero)
                sums[photo] += brightened - SIMD3(repeating: brightened.min())
            }
        }
        return sums
    }

    private static func rgb(_ photo: Photo, _ i: Int) -> SIMD3<Double> {
        SIMD3(Double(photo.pixels[i]), Double(photo.pixels[i + 1]), Double(photo.pixels[i + 2]))
    }

    /// The rows or columns up to `spotRadius` from `center`, inside a photo `size` across.
    private static func around(_ center: Int, _ size: Int) -> ClosedRange<Int> {
        max(center - spotRadius, 0)...min(center + spotRadius, size - 1)
    }

    /// The mean of the values `sums` adds up over the square `radius` pixels each way from (x, y), cut off at the
    /// edges.
    static func boxMean(_ sums: [Double], width: Int, height: Int, x: Int, y: Int, radius: Int = 1) -> Double {
        let (x0, y0) = (max(x - radius, 0), max(y - radius, 0))
        let (x1, y1) = (min(x + radius + 1, width), min(y + radius + 1, height))
        let sum = sums[y1 * (width + 1) + x1] - sums[y0 * (width + 1) + x1] - sums[y1 * (width + 1) + x0]
            + sums[y0 * (width + 1) + x0]
        return sum / Double((x1 - x0) * (y1 - y0))
    }

    static func summedArea(_ values: [Double], width: Int, height: Int) -> [Double] {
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
