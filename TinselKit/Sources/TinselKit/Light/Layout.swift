public struct Layout: Codable, Sendable, Equatable {
    public struct Point: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var z: Double

        public init(x: Double, y: Double, z: Double) {
            self.x = x
            self.y = y
            self.z = z
        }
    }

    /// "linear", "2d" or "3d".
    public var source: String
    public var synthesized: Bool?
    public var coordinates: [Point]

    public init(source: String, synthesized: Bool? = nil, coordinates: [Point]) {
        self.source = source
        self.synthesized = synthesized
        self.coordinates = coordinates
    }
}
