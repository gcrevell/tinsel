import Foundation

/// Lights that act as one. Their LEDs are numbered one after another, in member order.
public struct LightGroup: Sendable {
    public struct Member: Sendable {
        public var light: Light
        public var ledCount: Int
        public var isRGBW: Bool

        public init(light: Light, ledCount: Int, isRGBW: Bool = false) {
            self.light = light
            self.ledCount = ledCount
            self.isRGBW = isRGBW
        }
    }

    public var members: [Member]

    public init(_ members: [Member]) {
        self.members = members
    }

    public var ledCount: Int { members.reduce(0) { $0 + $1.ledCount } }

    /// Splits RGB frames for the whole group, one after another, into each member's frames.
    public func split(_ frames: [UInt8]) -> [[UInt8]] {
        let frameSize = ledCount * 3
        precondition(frameSize > 0 && frames.count % frameSize == 0, "\(frames.count) bytes aren't whole frames of \(ledCount) LEDs")
        var start = 0
        return members.map { member in
            let size = member.ledCount * 3
            defer { start += size }
            return stride(from: start, to: frames.count, by: frameSize).flatMap { frames[$0..<$0 + size] }
        }
    }

    public func liveFrames(_ frames: [[UInt8]]) -> [LiveFrames] {
        let shares = frames.map(split)
        return members.indices.map { i in
            LiveFrames(light: members[i].light, frames: shares.map { $0[i] }, isRGBW: members[i].isRGBW)
        }
    }

    /// Stores each member's share of the movie, then plays it on all of them together. Every light keeps
    /// its own time, so they drift apart as the movie loops.
    @discardableResult
    public func upload(name: String, fps: Int, frames: [UInt8]) async throws -> [Movie] {
        guard ledCount > 0, !frames.isEmpty, frames.count % (ledCount * 3) == 0 else {
            throw LightError("Movie data is \(frames.count) bytes, not a whole number of \(ledCount)-LED RGB frames")
        }
        let name = try checkedMovieName(name)
        if let rgbw = members.first(where: \.isRGBW) {
            throw LightError("\(rgbw.light.host) has RGBW LEDs, and Tinsel can only store movies on RGB lights")
        }
        let frameCount = frames.count / (ledCount * 3)
        _ = try await concurrently { try await members[$0].light.checkRoom(forFrames: frameCount) }
        let shares = split(frames)
        let movies = try await concurrently { i in
            try await members[i].light.upload(
                name: name, fps: fps, ledCount: members[i].ledCount, frames: Data(shares[i]), play: false)
        }
        try await play(movies)
        return movies
    }

    /// Plays one movie on each member, in member order.
    public func play(_ movies: [Movie]) async throws {
        precondition(movies.count == members.count, "\(movies.count) movies for \(members.count) lights")
        _ = try await concurrently { try await members[$0].light.playMovie(movies[$0].id) }
    }

    /// Runs `body` on every member's light at once.
    public func each(_ body: @escaping @Sendable (Light) async throws -> Void) async throws {
        _ = try await concurrently { try await body(members[$0].light) }
    }

    /// Waits for every member to finish, then fails naming each light that failed.
    private func concurrently<T: Sendable>(_ body: @escaping @Sendable (Int) async throws -> T) async throws -> [T] {
        let results = await withTaskGroup(of: (Int, Result<T, any Error>).self) { group in
            for i in members.indices {
                group.addTask {
                    do { return (i, .success(try await body(i))) } catch { return (i, .failure(error)) }
                }
            }
            var results = [Result<T, any Error>](repeating: .failure(CancellationError()), count: members.count)
            for await (i, result) in group { results[i] = result }
            return results
        }
        let failures = zip(members, results).compactMap { member, result -> String? in
            guard case .failure(let error) = result else { return nil }
            let message = error.localizedDescription
            return message.contains(member.light.host) ? message : "\(member.light.host): \(message)"
        }
        guard failures.isEmpty else { throw LightError(failures.joined(separator: " ")) }
        return try results.map { try $0.get() }
    }
}
