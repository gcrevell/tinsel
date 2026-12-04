import Foundation

public struct LightMode: RawRepresentable, Codable, Hashable, Sendable {
    public var rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let off = LightMode(rawValue: "off")
    public static let color = LightMode(rawValue: "color")
    public static let effect = LightMode(rawValue: "effect")
    public static let movie = LightMode(rawValue: "movie")
    public static let playlist = LightMode(rawValue: "playlist")
    public static let demo = LightMode(rawValue: "demo")
    public static let realtime = LightMode(rawValue: "rt")
}

public struct ModeState: Decodable, Sendable, Equatable {
    public var mode: LightMode
    /// The movie that's playing, in movie mode.
    public var movieID: Int?
    public var movieName: String?

    enum CodingKeys: String, CodingKey {
        case mode
        case movieID = "id"
        case movieName = "name"
    }
}

public struct RGB: Codable, Hashable, Sendable {
    public var red: Int
    public var green: Int
    public var blue: Int

    public init(red: Int, green: Int, blue: Int) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

public let maxLightNameLength = 32

extension Light {
    public func mode() async throws -> ModeState {
        try await call("GET", "led/mode")
    }

    public func setMode(_ mode: LightMode) async throws {
        let _: Empty = try await call("POST", "led/mode", json: ["mode": mode.rawValue])
    }

    /// 0 to 100.
    public func brightness() async throws -> Int {
        let level: Level = try await call("GET", "led/out/brightness")
        return level.mode == "disabled" ? 100 : level.value
    }

    public func setBrightness(_ percent: Int) async throws {
        let level = Level(mode: "enabled", type: "A", value: min(max(percent, 0), 100))
        let _: Empty = try await call("POST", "led/out/brightness", json: level)
    }

    public func color() async throws -> RGB {
        try await call("GET", "led/color")
    }

    public func showColor(_ color: RGB) async throws {
        let _: Empty = try await call("POST", "led/color", json: color)
        try await setMode(.color)
    }

    public func effectCount() async throws -> Int {
        let reply: EffectsReply = try await call("GET", "led/effects")
        return reply.effectsNumber
    }

    /// Effects are numbered from 0 to `effectCount() - 1`.
    public func playEffect(_ id: Int) async throws {
        let _: Empty = try await call("POST", "led/effects/current", json: ["effect_id": id])
        try await setMode(.effect)
    }

    /// The effect that's set, numbered as in `playEffect(_:)`, even while the light plays something else.
    public func currentEffect() async throws -> Int {
        let reply: CurrentEffect = try await call("GET", "led/effects/current")
        guard let id = reply.presetID ?? reply.effectID else {
            throw LightError("\(host) answered led/effects/current without preset_id or effect_id")
        }
        return id
    }

    public func rename(to name: String) async throws {
        guard (1...maxLightNameLength).contains(name.count) else {
            throw LightError("A light's name needs 1 to \(maxLightNameLength) characters, not \(name.count)")
        }
        let _: Empty = try await call("POST", "device_name", json: ["name": name])
    }
}

private struct Level: Codable {
    var mode: String
    var type: String?
    var value: Int
}

/// Older firmware answers with `effect_id` rather than `preset_id`.
private struct CurrentEffect: Decodable {
    var presetID: Int?
    var effectID: Int?

    enum CodingKeys: String, CodingKey {
        case presetID = "preset_id"
        case effectID = "effect_id"
    }
}

private struct EffectsReply: Decodable {
    var effectsNumber: Int

    enum CodingKeys: String, CodingKey {
        case effectsNumber = "effects_number"
    }
}
