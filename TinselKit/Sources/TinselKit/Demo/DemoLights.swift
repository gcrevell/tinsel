import Foundation

/// Lights that exist only in memory, for trying Tinsel without any and for screenshots.
public actor DemoLights: LightTransport {
    struct State {
        var name: String
        var layout: [Layout.Point]
        var mode: String
        var layoutSource = "3d"
        var brightness = 80
        var color = RGB.warmWhite
        var effectID = 0
        var movieID = 0
        var movies: [Movie] = []
        var pendingMovie: Movie?
        var availableFrames = 3000
    }

    /// Where each demo light's LEDs really are, which its layout starts out as.
    static let places = [
        "demo-tree-left": spiral(count: 400, turn: 0), "demo-tree-right": spiral(count: 400, turn: .pi),
        "demo-window": window(count: 250), "demo-porch": eave(count: 200),
    ]

    private var lights: [String: State] = [
        "demo-tree-left": State(name: "Tree Left", layout: places["demo-tree-left"]!, mode: "movie"),
        "demo-tree-right": State(name: "Tree Right", layout: places["demo-tree-right"]!, mode: "movie"),
        "demo-window": State(name: "Window", layout: places["demo-window"]!, mode: "color", layoutSource: "2d"),
        "demo-porch": State(name: "Porch", layout: places["demo-porch"]!, mode: "effect", layoutSource: "linear"),
    ]

    public static let hosts = ["demo-tree-left", "demo-tree-right", "demo-window", "demo-porch"]

    private let unplugged: Set<String>

    /// Lights in `unplugged` never answer, as if they'd been switched off at the wall.
    public init(unplugged: Set<String> = []) {
        self.unplugged = unplugged
        for (host, light) in lights {
            lights[host]?.movies = ["Glow", "Candy Cane", "Sparkle"].enumerated().map { id, name in
                Movie(id: id, name: name, uniqueID: "DEMO-\(id)", ledsPerFrame: light.layout.count, frameCount: 60, fps: 12)
            }
            lights[host]?.availableFrames -= 3 * 60
        }
    }

    public func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        if unplugged.contains(host) {
            throw URLError(.timedOut, userInfo: [NSLocalizedDescriptionKey: "The request timed out."])
        }
        guard var light = lights[host] else {
            throw URLError(.cannotFindHost, userInfo: [NSLocalizedDescriptionKey: "A server with the specified hostname could not be found."])
        }
        let body = request.body ?? Data()
        let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
        var reply: [String: Any] = [:]
        switch (request.method, request.path) {
        case ("POST", "login"):
            reply = ["authentication_token": Data(count: 8).base64EncodedString(), "challenge-response": "demo"]
        case ("POST", "verify"):
            break
        case ("GET", "gestalt"):
            reply = ["device_name": light.name, "number_of_led": light.layout.count, "led_profile": "RGB"]
        case ("GET", "fw/version"):
            reply = ["version": "demo"]
        case ("GET", "led/mode"):
            let movie = light.movies.first { $0.id == light.movieID }
            reply = light.mode == "movie" ? ["mode": "movie", "id": light.movieID, "name": movie?.name ?? ""] : ["mode": light.mode]
        case ("POST", "led/mode"):
            light.mode = fields["mode"] as? String ?? light.mode
        case ("GET", "led/out/brightness"):
            reply = ["mode": "enabled", "value": light.brightness]
        case ("POST", "led/out/brightness"):
            light.brightness = fields["value"] as? Int ?? light.brightness
        case ("GET", "led/color"):
            reply = try json(light.color)
        case ("POST", "led/color"):
            light.color = try JSONDecoder().decode(RGB.self, from: body)
        case ("GET", "led/effects"):
            reply = ["effects_number": 5]
        case ("GET", "led/effects/current"):
            reply = ["preset_id": light.effectID]
        case ("POST", "led/effects/current"):
            light.effectID = fields["effect_id"] as? Int ?? light.effectID
        case ("POST", "device_name"):
            light.name = fields["name"] as? String ?? light.name
        case ("GET", "movies"):
            reply = ["movies": try light.movies.map(json), "available_frames": light.availableFrames, "max_capacity": 3000, "max": 55]
        case ("POST", "movies/current"):
            light.movieID = fields["id"] as? Int ?? light.movieID
        case ("POST", "movies/new"):
            let descriptor = fields.merging(["id": light.movies.count]) { $1 }
            light.pendingMovie = try JSONDecoder().decode(Movie.self, from: JSONSerialization.data(withJSONObject: descriptor))
        case ("POST", "movies/full"):
            guard let movie = light.pendingMovie else { return LightResponse(status: 400, body: Data()) }
            light.movies.append(movie)
            light.availableFrames -= movie.frameCount
            light.pendingMovie = nil
        case ("GET", "led/layout/full"):
            reply = try json(Layout(source: light.layoutSource, coordinates: light.layout))
        case ("POST", "led/layout/full"):
            let layout = try JSONDecoder().decode(Layout.self, from: body)
            (light.layout, light.layoutSource) = (layout.coordinates, layout.source)
            reply = ["parsed_coordinates": light.layout.count]
        default:
            return LightResponse(status: 404, body: Data())
        }
        lights[host] = light
        reply["code"] = 1000
        return LightResponse(status: 200, body: try JSONSerialization.data(withJSONObject: reply))
    }

    private func json(_ value: some Encodable) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any] ?? [:]
    }

    /// One of two strings wound together up a cone.
    static func spiral(count: Int, turn: Double) -> [Layout.Point] {
        (0..<count).map { i in
            let t = Double(i) / Double(count)
            let angle = t * 14 * 2 * .pi + turn
            let radius = 0.85 * (1 - t) + 0.04
            return Layout.Point(x: radius * cos(angle), y: t * 0.95, z: radius * sin(angle))
        }
    }

    static func window(count: Int) -> [Layout.Point] {
        let corners = [(-0.8, 0.1), (0.8, 0.1), (0.8, 0.9), (-0.8, 0.9), (-0.8, 0.1)]
        let sides = zip(corners, corners.dropFirst()).map { ($0, $1) }
        return (0..<count).map { i in
            let position = Double(i) / Double(count) * Double(sides.count)
            let ((x0, y0), (x1, y1)) = sides[Int(position)]
            let t = position - position.rounded(.down)
            return Layout.Point(x: x0 + (x1 - x0) * t, y: y0 + (y1 - y0) * t, z: 0)
        }
    }

    /// Hung along a roof edge, dipping between hooks.
    static func eave(count: Int) -> [Layout.Point] {
        (0..<count).map { i in
            let t = Double(i) / Double(count - 1)
            return Layout.Point(x: t * 2 - 1, y: 0.8 - 0.06 * abs(sin(t * 10 * .pi)), z: 0)
        }
    }
}

extension AppModel {
    /// A model of the demo lights, with the two strings on the tree grouped.
    public static func demo(unplugged: Set<String> = []) -> AppModel {
        precondition(
            unplugged.isSubset(of: DemoLights.hosts),
            "Only demo lights can be unplugged: \(DemoLights.hosts.joined(separator: ", ")).")
        let frames = DemoFrames()
        let model = AppModel(file: nil, transport: DemoLights(unplugged: unplugged), packets: { frames })
        model.demoFrames = frames
        let lights = zip(DemoLights.hosts, [("Tree Left", 400), ("Tree Right", 400), ("Window", 250), ("Porch", 200)])
        for (host, (name, ledCount)) in lights {
            model.library.add(SavedLight(id: host, host: host, name: name, ledCount: ledCount))
        }
        try! model.library.save(SavedGroup(name: "Christmas Tree", lightIDs: Array(DemoLights.hosts.prefix(2))))
        return model
    }
}

/// Live's packets in the demo, which go nowhere.
public struct DroppedPackets: PacketSender {
    public init() {}
    public func send(_ packet: Data, to host: String, port: UInt16) {}
}
