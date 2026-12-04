import Foundation

public struct Movie: Codable, Hashable, Sendable, Identifiable {
    public var id: Int
    public var name: String
    public var uniqueID: String
    public var ledsPerFrame: Int
    public var frameCount: Int
    public var fps: Int

    public var duration: Double { Double(frameCount) / Double(max(fps, 1)) }

    enum CodingKeys: String, CodingKey {
        case id, name, fps
        case uniqueID = "unique_id"
        case ledsPerFrame = "leds_per_frame"
        case frameCount = "frames_number"
    }
}

public struct MovieStorage: Decodable, Sendable, Equatable {
    public var movies: [Movie]
    public var availableFrames: Int
    public var capacity: Int
    public var maxMovies: Int

    /// A 30-frame movie took 34 frames of a light's space, so this leaves room for that overhead.
    public var usableFrames: Int { max(0, availableFrames - 8) }

    enum CodingKeys: String, CodingKey {
        case movies
        case availableFrames = "available_frames"
        case capacity = "max_capacity"
        case maxMovies = "max"
    }
}

public let maxMovieNameLength = 15

/// The name without spaces around it, or an error if a light can't store it.
public func checkedMovieName(_ name: String) throws -> String {
    let name = name.trimmingCharacters(in: .whitespaces)
    guard (1...maxMovieNameLength).contains(name.count) else {
        throw LightError("A movie name needs 1 to \(maxMovieNameLength) characters, not \(name.count)")
    }
    return name
}

extension Light {
    public func movies() async throws -> MovieStorage {
        try await call("GET", "movies")
    }

    public func playMovie(_ id: Int) async throws {
        let _: Empty = try await call("POST", "movies/current", json: ["id": id])
        try await setMode(.movie)
    }

    /// Stores a movie of RGB frames, one after another, then plays it unless `play` is false.
    @discardableResult
    public func upload(name: String, fps: Int, ledCount: Int, frames: Data, play: Bool = true) async throws -> Movie {
        let name = try checkedMovieName(name)
        let frameSize = ledCount * 3
        guard !frames.isEmpty, frameSize > 0, frames.count % frameSize == 0 else {
            throw LightError("Movie data is \(frames.count) bytes, not a whole number of \(ledCount)-LED RGB frames")
        }
        let frameCount = frames.count / frameSize
        try await checkRoom(forFrames: frameCount)

        let uniqueID = UUID().uuidString
        let descriptor = NewMovie(
            name: name, uniqueID: uniqueID, descriptorType: "rgb_raw", ledsPerFrame: ledCount,
            frameCount: frameCount, fps: fps)
        let _: Empty = try await call("POST", "movies/new", json: descriptor)
        let _: Empty = try await call("POST", "movies/full", body: frames, contentType: "application/octet-stream")
        guard let movie = try await movies().movies.first(where: { $0.uniqueID == uniqueID }) else {
            throw LightError("\(host) accepted the upload but doesn't list movie \(uniqueID)")
        }
        if play {
            try await playMovie(movie.id)
        }
        return movie
    }

    /// Fails, saying why, if the light can't store another movie of `frameCount` frames.
    public func checkRoom(forFrames frameCount: Int) async throws {
        let stored = try await movies()
        guard stored.movies.count < stored.maxMovies else {
            throw LightError("\(host) already holds \(stored.maxMovies) movies, its limit. Delete some in the Twinkly app.")
        }
        guard frameCount <= stored.usableFrames else {
            throw LightError(
                "\(host) has room for \(stored.usableFrames) more frames, and this movie needs \(frameCount). "
                    + "Make it shorter or lower its frame rate.")
        }
    }
}

private struct NewMovie: Encodable {
    var name: String
    var uniqueID: String
    var descriptorType: String
    var ledsPerFrame: Int
    var frameCount: Int
    var fps: Int

    enum CodingKeys: String, CodingKey {
        case name, fps
        case uniqueID = "unique_id"
        case descriptorType = "descriptor_type"
        case ledsPerFrame = "leds_per_frame"
        case frameCount = "frames_number"
    }
}
