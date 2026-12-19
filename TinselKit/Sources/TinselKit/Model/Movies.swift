import Foundation

extension AppModel {
    /// The movies every light in `target` has, in its first light's order, or nil until each light has said.
    /// A group's movie is stored as a share on each of its lights, under the same name.
    public func movies(of target: Target) -> [Movie]? {
        let stored = members(of: target).map { movieStorage[$0.id] }
        guard let first = stored.first ?? nil, !stored.contains(nil) else { return nil }
        let others = stored.dropFirst().compactMap { $0 }
        return first.movies.filter { movie in others.allSatisfy { $0.movies.contains { $0.name == movie.name } } }
    }

    /// The storage of the light in `target` with the least room left, or nil until each light has said.
    public func movieStorage(of target: Target) -> MovieStorage? {
        let stored = members(of: target).map { movieStorage[$0.id] }
        guard !stored.contains(nil) else { return nil }
        return stored.compactMap { $0 }.min { $0.availableFrames < $1.availableFrames }
    }

    /// Asks each light in `target` which movies it has, and returns whether they all said.
    public func loadMovies(_ target: Target) async -> Bool {
        let lights = members(of: target).map { ($0.id, connection(to: $0)) }
        await withTaskGroup(of: (String, MovieStorage?).self) { group in
            for (id, light) in lights {
                group.addTask { (id, try? await light.movies()) }
            }
            for await (id, storage) in group where storage != nil { movieStorage[id] = storage }
        }
        return movies(of: target) != nil
    }

    /// Plays the movie called `name` on every light in `target`, each by its own ID for it.
    func playMovie(_ name: String, on target: Target) async {
        let ids = Dictionary(members(of: target).compactMap { light in
            movieStorage[light.id]?.movies.first { $0.name == name }.map { (connection(to: light).host, $0.id) }
        }) { first, _ in first }
        await perform(target) { light in
            guard let id = ids[light.host] else { throw LightError("\(light.host) doesn't have a movie called \(name).") }
            try await light.playMovie(id)
        }
    }
}
