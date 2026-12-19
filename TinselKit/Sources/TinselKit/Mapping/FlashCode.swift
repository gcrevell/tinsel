/// The colors every LED flashes at once while a scan finds them. Each LED's number is spelled out in base 3, a digit a
/// frame in red, green or blue, then three check digits. Any two LEDs' codes differ in at least three frames, so a code
/// with one or two frames read wrong is no LED's, rather than another LED's.
public struct FlashCode: Sendable {
    public let ledCount: Int
    /// How many base-3 digits each LED's number takes.
    let digits: Int

    /// How much each digit of an LED's number adds to each check digit: the columns of a ternary Hamming code.
    private static let checks = [
        [1, 1, 0], [1, 2, 0], [1, 0, 1], [1, 0, 2], [0, 1, 1], [0, 1, 2], [1, 1, 1], [1, 1, 2], [1, 2, 1], [1, 2, 2],
    ]

    public init(ledCount: Int) {
        var (digits, numbers) = (1, 3)
        while numbers < ledCount { (digits, numbers) = (digits + 1, numbers * 3) }
        precondition(digits <= Self.checks.count, "A scan can tell up to 59,049 LEDs apart, not \(ledCount)")
        (self.ledCount, self.digits) = (ledCount, digits)
    }

    /// How many frames each LED's code takes.
    public var length: Int { digits + 3 }

    /// How many photos a scan takes: one of each of `frames`.
    public var photoCount: Int { 4 + length }

    /// The color `led` shows in each frame of its code: 0 for red, 1 for green, 2 for blue.
    public func code(of led: Int) -> [Int] {
        var rest = led
        let number = (0..<digits).map { _ in
            defer { rest /= 3 }
            return rest % 3
        }
        let checks = (0..<3).map { row in
            (3 - number.indices.reduce(0) { $0 + number[$1] * Self.checks[$1][row] } % 3) % 3
        }
        return number + checks
    }

    /// The LED whose code is `colors`, or nil if no LED's is.
    public func led(for colors: [Int]) -> Int? {
        guard colors.count == length else { return nil }
        let led = colors[..<digits].reversed().reduce(0) { $0 * 3 + $1 }
        return led < ledCount && code(of: led) == colors ? led : nil
    }

    /// What the lights show for each photo of a scan, as RGB bytes for every LED: all off, then all red, all green and
    /// all blue at `level`, then each frame of the code.
    public func frames(level: UInt8) -> [[UInt8]] {
        let colors: [[UInt8]] = [[level, 0, 0], [0, level, 0], [0, 0, level]]
        let codes = (0..<ledCount).map(code)
        let solid = colors.map { color in Array(repeatElement(color, count: ledCount).joined()) }
        return [[UInt8](repeating: 0, count: ledCount * 3)] + solid
            + (0..<length).map { frame in codes.flatMap { colors[$0[frame]] } }
    }
}
