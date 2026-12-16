import Foundation
import simd

/// Takes color photos of the tree, like the phone's camera.
public protocol MappingCamera: Sendable {
    /// How long after a light is sent a frame until a photo shows it.
    var settle: Duration { get }
    /// How wide the camera sees along the longer side of its photos, in degrees, once it has taken one.
    var fieldOfView: Double { get }
    /// A photo for scan `scan`, which only the demo's camera needs to know.
    func photo(scan: Int) async throws -> Photo
}

extension AppModel {
    /// How bright each LED flashes while mapping, out of 255: bright enough to find, and dim enough that the camera
    /// doesn't wash its color out to white.
    nonisolated static let flashLevel: UInt8 = 128

    /// Finds every LED of `target` from where the camera is. It lights them all at once in each frame of their
    /// `FlashCode`, photographs each frame, then reads which LED each spot is from the colors it flashed. `progress`
    /// hears how many photos have been taken, of how many. The lights stay in realtime after, until `endMapping`.
    public func capture(
        _ target: Target, scan: Int, with camera: any MappingCamera, progress: (Int, Int) async -> Void = { _, _ in }
    ) async throws -> MappingView {
        try await stopLive()
        let group = lightGroup(target)
        let code = FlashCode(ledCount: group.ledCount)
        let frames = code.frames(level: Self.flashLevel)
        let preview = try mappingPreview()
        var photos: [Photo] = []
        for frame in frames {
            try Task.checkCancellation()
            try await preview.show(fps: 30, group.liveFrames([frame]))
            try await Task.sleep(for: camera.settle)
            let photo = try await camera.photo(scan: scan)
            if let first = photos.first, (photo.width, photo.height) != (first.width, first.height) {
                throw LightError("The camera turned partway through the scan. Hold it the same way, then try again.")
            }
            photos.append(photo)
            await progress(photos.count, frames.count)
        }
        let spots = await Task.detached { [photos] in Mapping.spots(in: photos, of: code) }.value
        let (width, height) = (Double(photos[0].width), Double(photos[0].height))
        let focalLength = max(width, height) / 2 / tan(camera.fieldOfView * .pi / 360) / height
        let downs = photos.compactMap(\.down)
        let down = downs.isEmpty ? nil : normalize(downs.reduce(.zero, +))
        return MappingView(focalLength: focalLength, center: width / 2 / height, spots: spots, down: down)
    }

    /// Lights the LEDs of `target` that none of `views` found in red, and turns the rest off, so it's clear where
    /// to scan from next. They stay that way until the next scan or `endMapping`.
    public func showUnmapped(_ target: Target, after views: [MappingView]) async throws {
        try await stopLive()
        let group = lightGroup(target)
        let found = Mapping.clearestScans(of: views, wires: group.members.map(\.ledCount))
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
    /// playing before the first scan. A canceled task doesn't start one, so it can't outlive `endMapping`.
    private func mappingPreview() throws -> LivePreview {
        try Task.checkCancellation()
        if let mapping { return mapping }
        let preview = try LivePreview(sender: packets())
        mapping = preview
        return preview
    }

    /// Works out where each LED of `target` is from the scans `capture` found.
    public func layout(from views: [MappingView], for target: Target) async throws -> MappedLayout {
        let wires = lightGroup(target).members.map(\.ledCount)
        return try await Task.detached { try Mapping.layout(from: views, wires: wires) }.value
    }

    /// Writes each light of `target` its share of `layout`. It keeps each light's layout from before first, so it can be restored.
    public func saveLayout(_ layout: MappedLayout, for target: Target) async throws {
        let group = lightGroup(target)
        keepLayouts(try await group.layouts(), of: target)
        try await group.setLayout(layout.points, isFlat: layout.isFlat)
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
