import Foundation

public struct LiveFrames: Sendable {
    public var light: Light
    /// RGB bytes for each frame, 3 for each of the light's LEDs.
    public var frames: [[UInt8]]
    public var isRGBW: Bool

    public init(light: Light, frames: [[UInt8]], isRGBW: Bool = false) {
        self.light = light
        self.frames = frames
        self.isRGBW = isRGBW
    }
}

/// Loops frames on lights in realtime mode until stopped, then switches each light back to what it was doing.
public actor LivePreview {
    private let port: UInt16
    private let modeCheckInterval: Duration
    private let socket: any PacketSender
    private var fps = 12
    private var lights: [LiveFrames] = []
    private var previousModes: [(Light, LightMode)] = []
    private var loop: Task<Void, Never>?

    public init(port: UInt16 = Realtime.port, modeCheckInterval: Duration = .seconds(5), sender: (any PacketSender)? = nil) throws {
        self.port = port
        self.modeCheckInterval = modeCheckInterval
        socket = try sender ?? UDPSocket()
    }

    public var isRunning: Bool { loop != nil }

    public func show(fps: Int, _ lights: [LiveFrames]) async throws {
        for live in lights where live.frames.isEmpty {
            throw LightError("Live has no frames for \(live.light.host)")
        }
        for live in lights where !previousModes.contains(where: { $0.0 === live.light }) {
            let mode = try await live.light.mode().mode
            previousModes.append((live.light, mode == .realtime ? .movie : mode))
            try await live.light.setMode(.realtime)
        }
        self.fps = max(1, fps)
        self.lights = lights.map { live in
            var live = live
            if live.isRGBW { live.frames = live.frames.map(Realtime.rgbw) }
            return live
        }
        if loop == nil {
            loop = Task { await run() }
        }
    }

    public func stop() async throws {
        loop?.cancel()
        await loop?.value
        loop = nil
        var errors: [String] = []
        for (light, mode) in previousModes {
            do {
                try await light.setMode(mode)
            } catch {
                errors.append("\(light.host): \(error.localizedDescription)")
            }
        }
        previousModes = []
        lights = []
        if !errors.isEmpty {
            throw LightError("Couldn't switch back from Live. " + errors.joined(separator: " "))
        }
    }

    private func run() async {
        let clock = ContinuousClock()
        var frame = 0
        var nextFrame = clock.now
        var nextCheck = clock.now + modeCheckInterval
        while !Task.isCancelled {
            if clock.now >= nextCheck {
                await keepRealtime()
                nextCheck = clock.now + modeCheckInterval
            }
            for live in lights {
                guard let token = try? await live.light.realtimeToken() else { continue }
                for packet in Realtime.packets(for: live.frames[frame % live.frames.count], token: token) {
                    try? socket.send(packet, to: live.light.address, port: port)
                }
            }
            frame += 1
            nextFrame += .seconds(1) / fps
            try? await Task.sleep(until: nextFrame, clock: clock)
        }
    }

    /// Home Assistant signing in to a light takes its only session, which voids the token in Live's packets,
    /// so the light drops back to its movie. Checking its mode signs in again, and then Live resumes.
    private func keepRealtime() async {
        for live in lights where (try? await live.light.mode().mode) != .realtime {
            try? await live.light.setMode(.realtime)
        }
    }
}
