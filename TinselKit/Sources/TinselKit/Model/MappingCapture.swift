import Foundation

/// A light's or group's layout worked out from the sides `capture` found, before it's saved.
public struct MappedLayout: Sendable {
    public var points: [Layout.Point]
    /// The side that saw each LED most clearly, or nil where no side did and it went between its neighbors.
    public var seenFrom: [Side?]

    public var stage: [LEDPoint] { points.enumerated().map { LEDPoint(x: $1.x, y: $1.y, z: $1.z, index: $0) } }
}

/// Takes grayscale photos of the tree, like the phone's camera.
public protocol MappingCamera: Sendable {
    /// How long after a light is sent a frame until a photo shows it.
    var settle: Duration { get }
    /// A photo from `side` of the tree, which only the demo's camera needs to know.
    func photo(from side: Side) async throws -> LumaImage
}

extension AppModel {
    /// Finds each LED of `target` from one side of the tree. It photographs the tree with every LED off, then lights
    /// each LED on its own in realtime and photographs it. `progress` hears the side so far after each LED, and the
    /// next LED waits for it to return, so it can pause the side.
    /// The lights stay in realtime after, until `endMapping`. The camera's guide line is the middle of each photo.
    public func capture(
        _ target: Target, from side: Side, with camera: any MappingCamera, progress: (MappingView) async -> Void = { _ in }
    ) async throws -> MappingView {
        try await stopLive()
        let group = lightGroup(target)
        let count = group.ledCount
        func lighting(_ led: Int?) -> [LiveFrames] {
            var frame = [UInt8](repeating: 0, count: count * 3)
            if let led { frame.replaceSubrange(led * 3..<led * 3 + 3, with: [255, 255, 255]) }
            return group.liveFrames([frame])
        }
        let preview = try mappingPreview()
        try await preview.show(fps: 30, lighting(nil))
        try await Task.sleep(for: camera.settle)
        let dark = try await camera.photo(from: side)
        var view = MappingView(side: side, center: Double(dark.width) / 2 / Double(dark.height), spots: [])
        for led in 0..<count {
            try Task.checkCancellation()
            try await preview.show(fps: 30, lighting(led))
            try await Task.sleep(for: camera.settle)
            let lit = try await camera.photo(from: side)
            guard (lit.width, lit.height) == (dark.width, dark.height) else {
                throw LightError("The camera turned partway through the side. Hold it the same way, then try again.")
            }
            view.spots.append(await Task.detached { Mapping.spot(lit: lit, dark: dark) }.value)
            await progress(view)
        }
        return view
    }

    /// Lights the LEDs of `target` that none of `views` found in red, and turns the rest off, so it's clear where
    /// to map from next. They stay that way until the next side or `endMapping`.
    public func showUnmapped(_ target: Target, after views: [MappingView]) async throws {
        try await stopLive()
        let group = lightGroup(target)
        let found = Mapping.clearestSides(of: views, wires: group.members.map(\.ledCount))
        let frame: [UInt8] = found.flatMap { $0 == nil ? [255, 0, 0] : [0, 0, 0] }
        try await mappingPreview().show(fps: 12, group.liveFrames([frame]))
    }

    /// Puts the lights back to what they were playing before mapping lit them.
    public func endMapping() async throws {
        let preview = mapping
        mapping = nil
        try await preview?.stop()
    }

    /// One realtime preview for the whole time a light is being mapped, so it remembers what the lights were
    /// playing before the first side. A canceled task doesn't start one, so it can't outlive `endMapping`.
    private func mappingPreview() throws -> LivePreview {
        try Task.checkCancellation()
        if let mapping { return mapping }
        let preview = try LivePreview(sender: packets())
        mapping = preview
        return preview
    }

    /// Works out where each LED of `target` is from the sides `capture` found.
    public func layout(from views: [MappingView], for target: Target) async throws -> MappedLayout {
        let wires = lightGroup(target).members.map(\.ledCount)
        return try await Task.detached {
            MappedLayout(points: try Mapping.layout(from: views, wires: wires), seenFrom: Mapping.clearestSides(of: views, wires: wires))
        }.value
    }

    /// Writes each light of `target` its share of `layout`. It keeps each light's layout from before first, so it can be restored.
    public func saveLayout(_ layout: MappedLayout, for target: Target) async throws {
        let group = lightGroup(target)
        keepLayouts(try await group.layouts(), of: target)
        try await group.setLayout(layout.points)
        await reloadLayouts(target)
    }

    /// Whether every light of `target` has a layout from before it was last mapped.
    public func hasOldLayout(_ target: Target) -> Bool {
        let members = members(of: target)
        return !members.isEmpty && members.allSatisfy { library.oldLayouts[$0.id] != nil }
    }

    /// Writes each light of `target` back its layout from before it was last mapped. Once they're written, it keeps
    /// the layouts they replaced in their place, so restoring again undoes it and a failed restore can be tried again.
    public func restoreOldLayout(for target: Target) async throws {
        guard hasOldLayout(target) else {
            throw LightError("\(name(of: target)) has no layout from before it was mapped. Map it again instead.")
        }
        let group = lightGroup(target)
        let replaced = try await group.layouts()
        try await group.restore(members(of: target).compactMap { library.oldLayouts[$0.id] })
        keepLayouts(replaced, of: target)
        await reloadLayouts(target)
    }

    private func keepLayouts(_ old: [Layout], of target: Target) {
        let ids = members(of: target).map(\.id)
        change { $0.oldLayouts.merge(zip(ids, old)) { $1 } }
    }

    private func reloadLayouts(_ target: Target) async {
        for light in members(of: target) { layouts[light.id] = nil }
        await loadLayouts(target)
    }
}
