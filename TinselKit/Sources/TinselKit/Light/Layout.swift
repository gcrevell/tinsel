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

extension Light {
    /// Replaces where the light thinks each LED is: x and z from -1 to 1, y from 0 at the floor to 1 at the top.
    public func setLayout(_ coordinates: [Layout.Point], ledCount: Int) async throws {
        guard coordinates.count == ledCount else {
            throw LightError("\(host) has \(ledCount) LEDs, so its layout needs \(ledCount) points, not \(coordinates.count)")
        }
        let layout = NewLayout(coordinates: coordinates)
        let reply: LayoutReply = try await call("POST", "led/layout/full", json: layout)
        guard reply.parsedCoordinates == ledCount else {
            throw LightError("\(host) read \(reply.parsedCoordinates) of the layout's \(ledCount) points")
        }
    }
}

private struct NewLayout: Encodable {
    var source = "3d"
    var synthesized = false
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
