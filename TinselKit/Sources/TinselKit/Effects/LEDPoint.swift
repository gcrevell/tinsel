import Foundation

public struct LEDPoint: Sendable, Hashable {
    public var x, y, z: Double
    public var index: Int

    public var angle: Double {
        (atan2(z, x) / (.pi * 2) + 1).truncatingRemainder(dividingBy: 1)
    }

    public init(x: Double, y: Double, z: Double, index: Int) {
        self.x = x
        self.y = y
        self.z = z
        self.index = index
    }
}
