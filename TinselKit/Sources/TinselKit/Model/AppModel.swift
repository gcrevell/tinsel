import Foundation
import Observation

public enum Target: Hashable, Sendable, Identifiable {
    case light(String)
    case group(UUID)

    public var id: Self { self }
}

/// What Tinsel last heard from a light.
public enum Reach: Equatable, Sendable {
    case online(LightStatus)
    case offline(String)
}

/// The lights and groups Tinsel knows about, and how each light was the last time Tinsel asked.
@Observable
@MainActor
public final class AppModel {
    public internal(set) var library: Library
    public internal(set) var reach: [String: Reach] = [:]
    public internal(set) var layouts: [String: Layout] = [:]
    /// How many built-in effects each light has, once it has said.
    public internal(set) var effectCounts: [String: Int] = [:]
    /// Which movies each light has, and how much room it has left, once it has said.
    public internal(set) var movieStorage: [String: MovieStorage] = [:]
    /// The last thing that went wrong, for the app to show.
    public var problem: String?
    /// The color, effect or movie each light or group is changing to, until its lights have it.
    public internal(set) var choosing: [Target: Choice] = [:]
    /// The light or group the Studio is playing on in realtime.
    public internal(set) var liveTarget: Target?
    @ObservationIgnored var sending: [Target: (number: Int, task: Task<Void, Never>)] = [:]
    @ObservationIgnored private var file: LibraryFile?
    @ObservationIgnored private let transport: any LightTransport
    @ObservationIgnored let packets: @Sendable () throws -> any PacketSender
    @ObservationIgnored var live: LivePreview?
    @ObservationIgnored var mapping: LivePreview?
    @ObservationIgnored var demoFrames: DemoFrames?
    @ObservationIgnored private var connections: [String: Light] = [:]
    /// What each light was playing the last time it was on, to go back to when it's turned on.
    @ObservationIgnored var lastOnModes: [String: LightMode] = [:]

    public init(
        file: LibraryFile?, transport: any LightTransport = HTTPLightTransport(),
        packets: @escaping @Sendable () throws -> any PacketSender = { try UDPSocket() }
    ) {
        self.transport = transport
        self.packets = packets
        do {
            library = try file?.load() ?? Library()
            self.file = file
        } catch {
            library = Library()
            problem = "\(error.localizedDescription) Tinsel won't save changes until that file is fixed or deleted."
        }
    }

    public func members(of target: Target) -> [SavedLight] {
        switch target {
        case .light(let id): library.light(id).map { [$0] } ?? []
        case .group(let id): library.group(id).map(library.lights(in:)) ?? []
        }
    }

    public func name(of target: Target) -> String {
        switch target {
        case .light(let id): library.light(id)?.name ?? ""
        case .group(let id): library.group(id)?.name ?? ""
        }
    }

    public func connection(to saved: SavedLight) -> Light {
        if let light = connections[saved.id], light.host == saved.host { return light }
        let light = Light(host: saved.host, transport: transport)
        connections[saved.id] = light
        return light
    }

    public func lightGroup(_ target: Target) -> LightGroup {
        LightGroup(members(of: target).map {
            LightGroup.Member(light: connection(to: $0), ledCount: $0.ledCount, isRGBW: $0.isRGBW)
        })
    }

    /// Asks each light in `target`, or every light, how it's set.
    public func refresh(_ target: Target? = nil) async {
        let lights = target.map(members(of:)) ?? library.lights
        let connections = lights.map { ($0.id, connection(to: $0)) }
        await withDiscardingTaskGroup { group in
            for (id, light) in connections {
                group.addTask {
                    let reach: Reach
                    do { reach = .online(try await light.status()) } catch { reach = .offline(error.localizedDescription) }
                    await self.record(reach, for: id)
                }
            }
        }
    }

    private func record(_ reach: Reach, for id: String) {
        self.reach[id] = reach
        if case .online(let status) = reach, ![.off, .realtime, .demo].contains(status.mode.mode) {
            lastOnModes[id] = status.mode.mode
        }
    }

    /// Runs `action` on every light in `target` at once, then reads back how they're set.
    public func perform(_ target: Target, _ action: @escaping @Sendable (Light) async throws -> Void) async {
        do {
            try await lightGroup(target).each(action)
        } catch {
            problem = error.localizedDescription
        }
        await refresh(target)
    }

    /// Adds the light at `host`, or updates the saved one if it has moved there.
    @discardableResult
    public func addLight(host: String) async throws -> SavedLight {
        let host = host.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty else { throw LightError("Type the light's IP address, like 10.0.0.21.") }
        let gestalt: Gestalt
        do {
            gestalt = try await Light(host: host, transport: transport).gestalt()
        } catch let error as URLError {
            throw LightError(
                "No light answered at \(host). Check that it's switched on and on the same Wi-Fi as this device. (\(error.localizedDescription))")
        }
        try Task.checkCancellation()
        let saved = SavedLight(host: host, gestalt: gestalt)
        change { $0.add(saved) }
        await refresh(.light(saved.id))
        return saved
    }

    public func removeLight(_ id: String) {
        change { $0.removeLight(id) }
        connections[id] = nil
        reach[id] = nil
        movieStorage[id] = nil
        layouts[id] = nil
        effectCounts[id] = nil
    }

    public func save(_ group: SavedGroup) throws {
        try change { try $0.save(group) }
    }

    public func removeGroup(_ id: UUID) {
        change { $0.removeGroup(id) }
    }

    func change(_ edit: (inout Library) throws -> Void) rethrows {
        try edit(&library)
        guard let file else { return }
        do {
            try file.save(library)
        } catch {
            problem = "Tinsel couldn't save its lights to \(file.url.path): \(error.localizedDescription)"
        }
    }
}
