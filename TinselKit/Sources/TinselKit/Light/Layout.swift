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

    /// Whether the layout says where each LED really is, flat or in 3D, rather than a line or a guess.
    public var isMapped: Bool {
        (source == "2d" || source == "3d") && synthesized != true
    }

    public var hasDepth: Bool { source == "3d" }
}

extension Light {
    /// Replaces where the light thinks each LED is: x and z from -1 to 1, y from 0 at the floor to 1 at the top. A
    /// flat layout has z 0 throughout.
    public func setLayout(_ coordinates: [Layout.Point], ledCount: Int, isFlat: Bool = false) async throws {
        try await setLayout(Layout(source: isFlat ? "2d" : "3d", synthesized: false, coordinates: coordinates), ledCount: ledCount)
    }

    /// Writes `layout` as it is, such as a copy kept from before the light was mapped.
    public func setLayout(_ layout: Layout, ledCount: Int) async throws {
        let count = layout.coordinates.count
        guard count == ledCount else {
            throw LightError("\(host) has \(ledCount) LEDs, so its layout needs \(ledCount) points, not \(count)")
        }
        let layout = NewLayout(source: layout.source, synthesized: layout.synthesized ?? false, coordinates: layout.coordinates)
        let reply: LayoutReply = try await call("POST", "led/layout/full", json: layout)
        guard reply.parsedCoordinates == ledCount else {
            throw LightError("\(host) read \(reply.parsedCoordinates) of the layout's \(ledCount) points")
        }
    }
}

private struct NewLayout: Encodable {
    var source: String
    var synthesized: Bool
    var aspectXY = 0
    var aspectXZ = 0
    var coordinates: [Layout.Point]
}

private struct LayoutReply: Decodable {
    var parsedCoordinates: Int

    enum CodingKeys: String, CodingKey {
        case parsedCoordinates = "parsed_coordinates"
    }
}
