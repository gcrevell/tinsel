extension AppModel {
    /// Draws the Studio's pattern across `target` as a movie, stores it on each light, and plays it.
    public func upload(_ studio: Studio, to target: Target) async throws {
        guard let points = points(for: target) else {
            throw LightError("Tinsel hasn't read where \(name(of: target))'s LEDs are yet.")
        }
        let (effect, options, brightness, frameCount) = (studio.effect, studio.options, studio.brightness, studio.frameCount)
        let frames = try await Task.detached {
            try PatternRenderer(effect: effect, options: options, brightness: brightness, points: points).movie(frameCount: frameCount)
        }.value
        try await lightGroup(target).upload(name: studio.movieName, fps: studio.fps, frames: frames)
        _ = await loadMovies(target)
        await refresh(target)
    }
}
