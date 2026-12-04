import Foundation

typealias Shade = (Double, Double, Double)

let tau = Double.pi * 2
func frac(_ v: Double) -> Double { v - floor(v) }
func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }
func smooth(_ v: Double) -> Double { v * v * (3 - 2 * v) }

/// Hue, saturation and value from 0 to 1, as red, green and blue from 0 to 255.
public func hsv(_ h: Double, _ s: Double = 1, _ v: Double = 1) -> (Double, Double, Double) {
    let h = frac(h) * 6
    guard h.isFinite else { return (.nan, .nan, .nan) }
    let i = floor(h)
    let f = h - i
    let p = v * (1 - s)
    let q = v * (1 - s * f)
    let u = v * (1 - s * (1 - f))
    let (r, g, b) = [(v, u, p), (q, v, p), (p, v, u), (p, q, v), (u, p, v), (v, p, q)][Int(i) % 6]
    return (r * 255, g * 255, b * 255)
}

func hexToRgb(_ hex: String) -> Shade {
    let n = hex.dropFirst().prefix { $0.isASCII && $0.isHexDigit }.reduce(UInt32(0)) { $0 &* 16 &+ UInt32($1.hexDigitValue ?? 0) }
    return (Double(n >> 16 & 255), Double(n >> 8 & 255), Double(n & 255))
}

func mix(_ a: Shade, _ b: Shade, _ k: Double) -> Shade {
    (a.0 + (b.0 - a.0) * k, a.1 + (b.1 - a.1) * k, a.2 + (b.2 - a.2) * k)
}

func scale(_ c: Shade, _ k: Double) -> Shade { (c.0 * k, c.1 * k, c.2 * k) }

func band(_ v: Double, _ width: Double, softness: Double = 0.35) -> Double {
    let d = abs(frac(v + 0.5) - 0.5) * 2
    let edge = width * softness
    return clamp01((width - d) / max(edge, 1e-3) + 0.5)
}

func seeded(_ i: Int) -> Double {
    let s = sin(Double(i) * 12.9898 + 78.233) * 43758.5453
    return s - floor(s)
}

/// V8's Math.hypot, which differs from sqrt(x² + y² + z²) in the last bit.
func jsHypot(_ values: Double...) -> Double {
    let values = values.map(abs)
    if values.contains(.infinity) { return .infinity }
    if values.contains(where: \.isNaN) { return .nan }
    let largest = values.max() ?? 0
    if largest == 0 { return 0 }
    var sum = 0.0, compensation = 0.0
    for value in values {
        let n = value / largest
        let summand = n * n - compensation
        let preliminary = sum + summand
        compensation = (preliminary - sum) - summand
        sum = preliminary
    }
    return sum.squareRoot() * largest
}

let axes: [String: @Sendable (LEDPoint) -> Double] = [
    "up": { $0.y },
    "down": { 1 - $0.y },
    "around": { $0.angle },
    "across": { ($0.x + 1) / 2 },
    "front": { ($0.z + 1) / 2 },
]
