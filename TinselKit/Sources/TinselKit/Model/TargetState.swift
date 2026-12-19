import Foundation

public enum TargetState: Equatable, Sendable {
    case unknown
    /// Why, naming each light that's offline in a group.
    case offline(String)
    case off
    case on(LightStatus)
}

public enum MapState: Equatable, Sendable {
    case unmapped
    /// Mapped without depth, since the lights are flat or were only scanned from about one spot.
    case flat
    case inDepth
}

extension AppModel {
    /// How a light or group is, from the last time Tinsel asked. A group is on when any of its lights is.
    public func state(of target: Target) -> TargetState {
        let members = members(of: target)
        var statuses: [LightStatus] = []
        var problems: [String] = []
        for light in members {
            switch reach[light.id] {
            case nil: return .unknown
            case .offline(let reason): problems.append(members.count == 1 ? reason : "\(light.name): \(reason)")
            case .online(let status): statuses.append(status)
            }
        }
        if !problems.isEmpty { return .offline(problems.joined(separator: "\n")) }
        guard let status = statuses.first(where: { $0.mode.mode != .off }) else {
            return statuses.isEmpty ? .unknown : .off
        }
        return .on(status)
    }

    /// Turns every light in `target` off, or back on to what it was last playing.
    public func setPower(_ target: Target, on: Bool) async {
        let modes = Dictionary(uniqueKeysWithValues: members(of: target).map {
            (connection(to: $0).host, lastOnModes[$0.id] ?? .movie)
        })
        await perform(target) { light in try await light.setMode(on ? modes[light.host] ?? .movie : .off) }
    }

    /// How bright `target` is in percent: the light its state describes, or its first light while they're all off.
    /// Nil until every light has answered.
    public func brightness(of target: Target) -> Int? {
        switch state(of: target) {
        case .on(let status): status.brightness
        case .off: members(of: target).lazy.compactMap { light -> Int? in
            if case .online(let status) = self.reach[light.id] { status.brightness } else { nil }
        }.first
        case .unknown, .offline: nil
        }
    }

    public func setBrightness(_ target: Target, to percent: Int) async {
        await perform(target) { try await $0.setBrightness(percent) }
    }

    /// Turns every light in `target` on, if it's off, showing `color` on every LED.
    public func setColor(_ target: Target, to color: RGB) async {
        await perform(target) { try await $0.showColor(color) }
    }

    /// How many built-in effects every light in `target` has, or nil until each one has said.
    public func effectCount(of target: Target) -> Int? {
        let counts = members(of: target).map { effectCounts[$0.id] }
        guard !counts.isEmpty, !counts.contains(nil) else { return nil }
        return counts.compactMap { $0 }.min()
    }

    /// Asks each light in `target` that hasn't said yet how many effects it has, and returns whether they all have now.
    public func loadEffectCounts(_ target: Target) async -> Bool {
        let missing = members(of: target).filter { effectCounts[$0.id] == nil }.map { ($0.id, connection(to: $0)) }
        await withTaskGroup(of: (String, Int?).self) { group in
            for (id, light) in missing {
                group.addTask { (id, try? await light.effectCount()) }
            }
            for await (id, count) in group { effectCounts[id] = count }
        }
        return effectCount(of: target) != nil
    }

    /// Reads the layout of each light in `target`, or of every light, that Tinsel hasn't read yet.
    public func loadLayouts(_ target: Target? = nil) async {
        let missing = (target.map(members(of:)) ?? library.lights).filter { layouts[$0.id] == nil }.map { ($0.id, connection(to: $0)) }
        await withTaskGroup(of: (String, Layout?).self) { group in
            for (id, light) in missing {
                group.addTask { (id, try? await light.layout()) }
            }
            for await (id, layout) in group { layouts[id] = layout }
        }
    }

    /// Every LED in `target`, or nil until each light's layout has been read and fits its LEDs.
    public func points(for target: Target) -> [LEDPoint]? {
        let members = members(of: target)
        let layouts = members.compactMap { self.layouts[$0.id] }
        guard !members.isEmpty, layouts.count == members.count else { return nil }
        return try? lightGroup(target).points(from: layouts)
    }

    /// Whether every light in `target` knows where its LEDs are, and whether in 3D or only flat, or nil until each
    /// one's layout has been read.
    public func mapState(of target: Target) -> MapState? {
        let members = members(of: target)
        let layouts = members.compactMap { self.layouts[$0.id] }
        guard !members.isEmpty, layouts.count == members.count else { return nil }
        guard layouts.allSatisfy(\.isMapped) else { return .unmapped }
        return layouts.allSatisfy(\.hasDepth) ? .inDepth : .flat
    }
}
