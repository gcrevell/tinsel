import Foundation

/// A light Tinsel has been told about.
public struct SavedLight: Codable, Hashable, Sendable, Identifiable {
    /// The light's MAC address, which stays the same when its IP address changes.
    public var id: String
    public var host: String
    public var name: String
    public var ledCount: Int
    public var isRGBW: Bool

    public init(id: String, host: String, name: String, ledCount: Int, isRGBW: Bool = false) {
        self.id = id
        self.host = host
        self.name = name
        self.ledCount = ledCount
        self.isRGBW = isRGBW
    }

    public init(host: String, gestalt: Gestalt) {
        self.init(
            id: gestalt.mac ?? gestalt.uuid ?? host, host: host, name: gestalt.deviceName,
            ledCount: gestalt.ledCount, isRGBW: gestalt.bytesPerLED == 4)
    }
}

public struct SavedGroup: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var lightIDs: [String]

    public init(id: UUID = UUID(), name: String, lightIDs: [String]) {
        self.id = id
        self.name = name
        self.lightIDs = lightIDs
    }
}

/// The lights and groups Tinsel keeps between launches. A light is in at most one group, because mapping a
/// group writes its lights' layouts.
public struct Library: Codable, Sendable, Equatable {
    public private(set) var lights: [SavedLight] = []
    public private(set) var groups: [SavedGroup] = []
    /// Each light's layout from before it was last mapped, by light ID, to restore if the new one looks wrong.
    public internal(set) var oldLayouts: [String: Layout] = [:]

    public init() {}

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        lights = try container.decode([SavedLight].self, forKey: .lights)
        groups = try container.decode([SavedGroup].self, forKey: .groups)
        oldLayouts = try container.decodeIfPresent([String: Layout].self, forKey: .oldLayouts) ?? [:]
    }

    public func light(_ id: String) -> SavedLight? {
        lights.first { $0.id == id }
    }

    public func group(_ id: UUID) -> SavedGroup? {
        groups.first { $0.id == id }
    }

    public func group(containing lightID: String) -> SavedGroup? {
        groups.first { $0.lightIDs.contains(lightID) }
    }

    public func lights(in group: SavedGroup) -> [SavedLight] {
        group.lightIDs.compactMap(light)
    }

    /// Adds a light, or updates the one with the same ID, such as a light that's moved to a new address.
    public mutating func add(_ light: SavedLight) {
        if let index = lights.firstIndex(where: { $0.id == light.id }) {
            lights[index] = light
        } else {
            lights.append(light)
        }
    }

    /// Removes a light and takes it out of its group, removing the group if that leaves it empty.
    public mutating func removeLight(_ id: String) {
        lights.removeAll { $0.id == id }
        for index in groups.indices {
            groups[index].lightIDs.removeAll { $0 == id }
        }
        groups.removeAll { $0.lightIDs.isEmpty }
        oldLayouts[id] = nil
    }

    /// Adds a group or updates the one with its ID, taking its lights out of any other group.
    public mutating func save(_ group: SavedGroup) throws {
        var group = group
        group.name = group.name.trimmingCharacters(in: .whitespaces)
        guard !group.name.isEmpty else { throw LightError("Give the group a name") }
        guard group.lightIDs.count >= 2 else { throw LightError("A group needs at least two lights") }
        if let unknown = group.lightIDs.first(where: { light($0) == nil }) {
            throw LightError("There's no light \(unknown) to put in the group. Add it first.")
        }
        for index in groups.indices where groups[index].id != group.id {
            groups[index].lightIDs.removeAll(where: group.lightIDs.contains)
        }
        groups.removeAll { $0.lightIDs.isEmpty }
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            groups[index] = group
        } else {
            groups.append(group)
        }
    }

    public mutating func removeGroup(_ id: UUID) {
        groups.removeAll { $0.id == id }
    }
}

/// Where the library is kept, as JSON.
public struct LibraryFile: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// An empty library if the file isn't there yet.
    public func load() throws -> Library {
        guard FileManager.default.fileExists(atPath: url.path) else { return Library() }
        do {
            return try JSONDecoder().decode(Library.self, from: Data(contentsOf: url))
        } catch {
            throw LightError("Tinsel couldn't read its saved lights in \(url.path): \(error.localizedDescription)")
        }
    }

    public func save(_ library: Library) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(library).write(to: url, options: .atomic)
    }
}
