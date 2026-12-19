extension LightGroup {
    /// Every member's layout, in member order.
    public func layouts() async throws -> [Layout] {
        try await concurrently { try await members[$0].light.layout() }
    }

    /// The members' LEDs as one set, numbered across the group in member order.
    public func points(from layouts: [Layout]) throws -> [LEDPoint] {
        precondition(layouts.count == members.count, "\(layouts.count) layouts for \(members.count) lights")
        var points: [LEDPoint] = []
        for (member, layout) in zip(members, layouts) {
            guard layout.coordinates.count == member.ledCount else {
                throw LightError(
                    "\(member.light.host)'s layout has \(layout.coordinates.count) points for its \(member.ledCount) LEDs. Map the group again.")
            }
            let start = points.count
            points += layout.coordinates.enumerated().map { LEDPoint(x: $1.x, y: $1.y, z: $1.z, index: start + $0) }
        }
        return points
    }

    /// Writes each member its share of a layout for the whole group.
    public func setLayout(_ coordinates: [Layout.Point], isFlat: Bool = false) async throws {
        guard coordinates.count == ledCount else {
            throw LightError("The group has \(ledCount) LEDs, so its layout needs \(ledCount) points, not \(coordinates.count)")
        }
        var start = 0
        let shares = members.map { member in
            defer { start += member.ledCount }
            return Array(coordinates[start..<start + member.ledCount])
        }
        _ = try await concurrently { try await members[$0].light.setLayout(shares[$0], ledCount: members[$0].ledCount, isFlat: isFlat) }
    }

    /// Writes each member back a layout it had, such as the copies `layouts()` read before mapping.
    public func restore(_ layouts: [Layout]) async throws {
        precondition(layouts.count == members.count, "\(layouts.count) layouts for \(members.count) lights")
        _ = try await concurrently { try await members[$0].light.setLayout(layouts[$0], ledCount: members[$0].ledCount) }
    }
}
