import Foundation

/// Takes grayscale photos of the tree, like the phone's camera.
public protocol MappingCamera: Sendable {
    /// How long after a light is sent a frame until a photo shows it.
    var settle: Duration { get }
    /// A photo from `side` of the tree, which only the demo's camera needs to know.
    func photo(from side: Side) async throws -> LumaImage
}

extension AppModel {
    /// Finds each LED of `target` from one side of the tree. It photographs the tree with every LED off, then lights
    /// each LED on its own in realtime and photographs it. `progress` hears the side so far after each LED.
    /// The lights go back to what they were playing after, even when the camera fails or the task is canceled.
    /// The camera's guide line is the middle of each photo.
    public func capture(
        _ target: Target, from side: Side, with camera: any MappingCamera, progress: (MappingView) -> Void = { _ in }
    ) async throws -> MappingView {
        try await stopLive()
        let group = lightGroup(target)
        let count = group.ledCount
        func lighting(_ led: Int?) -> [LiveFrames] {
            var frame = [UInt8](repeating: 0, count: count * 3)
            if let led { frame.replaceSubrange(led * 3..<led * 3 + 3, with: [255, 255, 255]) }
            return group.liveFrames([frame])
        }
        let preview = try LivePreview(sender: packets())
        do {
            try await preview.show(fps: 30, lighting(nil))
            try await Task.sleep(for: camera.settle)
            let dark = try await camera.photo(from: side)
            var view = MappingView(side: side, center: Double(dark.width) / 2 / Double(dark.height), spots: [])
            for led in 0..<count {
                try await preview.show(fps: 30, lighting(led))
                try await Task.sleep(for: camera.settle)
                let lit = try await camera.photo(from: side)
                guard (lit.width, lit.height) == (dark.width, dark.height) else {
                    throw LightError("The camera turned partway through the side. Hold it the same way, then try again.")
                }
                view.spots.append(await Task.detached { Mapping.spot(lit: lit, dark: dark) }.value)
                progress(view)
            }
            try await preview.stop()
            return view
        } catch {
            try? await Task { try await preview.stop() }.value
            throw error
        }
    }

    /// Works out where each LED of `target` is from the sides `capture` found, and writes each light its share.
    public func saveMap(from views: [MappingView], for target: Target) async throws {
        let group = lightGroup(target)
        let wires = group.members.map(\.ledCount)
        try await group.setLayout(try await Task.detached { try Mapping.layout(from: views, wires: wires) }.value)
        for light in members(of: target) { layouts[light.id] = nil }
        await loadLayouts(target)
    }
}
