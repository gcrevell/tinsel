extension AppModel {
    /// Draws the Studio's pattern across `target` as a movie, stores it on each light, and plays it.
    /// Live stops first, since it would switch the lights back to itself.
    public func upload(_ studio: Studio, to target: Target) async throws {
        let frames = try await movie(of: studio, across: target)
        try await stopLive()
        try await lightGroup(target).upload(name: studio.movieName, fps: studio.fps, frames: frames)
        _ = await loadMovies(target)
        await refresh(target)
    }

    /// Plays the Studio's pattern on `target` in realtime, without storing it, until Live stops.
    /// Moving Live to another light or group puts the first back to what it was playing.
    public func showLive(_ studio: Studio, on target: Target) async throws {
        let frames = try await movie(of: studio, across: target)
        try Task.checkCancellation()
        if let liveTarget, liveTarget != target { try await stopLive() }
        let group = lightGroup(target), frameSize = group.ledCount * 3
        let preview = try live ?? LivePreview(sender: packets())
        live = preview
        liveTarget = target
        let split = stride(from: 0, to: frames.count, by: frameSize).map { Array(frames[$0..<$0 + frameSize]) }
        try await preview.show(fps: studio.fps, group.liveFrames(split))
    }

    /// Stops Live, and puts its lights back to what they were playing.
    public func stopLive() async throws {
        guard let target = liveTarget else { return }
        liveTarget = nil
        try await live?.stop()
        await refresh(target)
    }

    /// The Studio's pattern drawn across `target`, one frame after another.
    private func movie(of studio: Studio, across target: Target) async throws -> [UInt8] {
        guard let points = points(for: target) else {
            throw LightError("Tinsel hasn't read where \(name(of: target))'s LEDs are yet.")
        }
        let (effect, options, brightness, frameCount) = (studio.effect, studio.options, studio.brightness, studio.frameCount)
        return try await Task.detached {
            try PatternRenderer(effect: effect, options: options, brightness: brightness, points: points).movie(frameCount: frameCount)
        }.value
    }
}
