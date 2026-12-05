import Foundation
import Testing
@testable import TinselKit

/// A stand-in for a light's `/xled/v1` API that keeps its state in memory.
actor FakeLight: LightTransport {
    var name = "Tree"
    var ledCount = 4
    var ledProfile = "RGB"
    var layout = Layout(source: "3d", coordinates: (0..<4).map { .init(x: Double($0) / 4, y: 0.5, z: 0) })
    private(set) var mode = "movie"
    private(set) var movieID = 0
    /// nil until set, as on a light that's never been dimmed.
    private(set) var brightness: Int?
    private(set) var color = ["red": 0, "green": 0, "blue": 0]
    private(set) var effectID = 0
    private var currentEffectKey = "preset_id"
    var availableFrames = 100
    var maxMovies = 55
    private(set) var movies: [[String: Any]] = [
        ["id": 0, "name": "Glow", "unique_id": "GLOW", "descriptor_type": "rgb_raw", "leds_per_frame": 4, "frames_number": 2, "fps": 12]
    ]
    private(set) var uploads: [Data] = []
    private var pendingMovie: [String: Any]?
    private(set) var token: String?
    private(set) var logins = 0
    private(set) var challenges: [Data] = []
    private(set) var calls: [String] = []
    private var codes: [String: Int] = [:]
    private var statuses: [String: Int] = [:]

    func expireToken() {
        token = "expired"
    }

    func answer(_ path: String, code: Int) {
        codes[path] = code
    }

    /// Answers every call to `path`, or only those of one method given as "POST led/layout/full", with `status`.
    func answer(_ path: String, status: Int?) {
        statuses[path] = status
    }

    func set(ledProfile: String) {
        self.ledProfile = ledProfile
    }

    func set(layout: Layout) {
        self.layout = layout
    }

    func set(mode: String) {
        self.mode = mode
    }

    func set(currentEffectKey: String) {
        self.currentEffectKey = currentEffectKey
    }

    func set(availableFrames: Int, maxMovies: Int = 55) {
        self.availableFrames = availableFrames
        self.maxMovies = maxMovies
    }

    func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        calls.append("\(request.method) \(request.path)")
        let openPaths: Set = ["login", "gestalt", "fw/version"]
        if !openPaths.contains(request.path) && request.token != token {
            return LightResponse(status: 401, body: Data())
        }
        if let status = statuses["\(request.method) \(request.path)"] ?? statuses[request.path] {
            return LightResponse(status: status, body: Data())
        }
        let body = request.body.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
        guard var reply = try reply(to: request, body: body) else {
            return LightResponse(status: 404, body: Data())
        }
        reply["code"] = codes[request.path] ?? 1000
        return LightResponse(status: 200, body: try JSONSerialization.data(withJSONObject: reply))
    }

    private func reply(to request: LightRequest, body: [String: Any]) throws -> [String: Any]? {
        switch (request.method, request.path) {
        case ("POST", "login"):
            logins += 1
            challenges.append(Data(base64Encoded: body["challenge"] as? String ?? "") ?? Data())
            let token = Data(String(format: "tok%05d", logins).utf8).base64EncodedString()
            self.token = token
            return ["authentication_token": token, "challenge-response": "response", "authentication_token_expires_in": 14400]
        case ("POST", "verify"):
            return body["challenge-response"] as? String == "response" ? [:] : nil
        case ("GET", "gestalt"):
            return ["device_name": name, "number_of_led": ledCount, "led_profile": ledProfile, "product_code": "TWS400STP"]
        case ("GET", "fw/version"):
            return ["version": "2.8.15"]
        case ("GET", "led/mode"):
            let movie = movies.first { $0["id"] as? Int == movieID }
            return mode == "movie" ? ["mode": mode, "id": movieID, "name": movie?["name"] ?? ""] : ["mode": mode]
        case ("POST", "led/mode"):
            mode = try #require(body["mode"] as? String)
            return [:]
        case ("GET", "led/out/brightness"):
            return brightness.map { ["mode": "enabled", "value": $0] } ?? ["mode": "disabled", "value": 0]
        case ("POST", "led/out/brightness"):
            #expect(body["mode"] as? String == "enabled" && body["type"] as? String == "A")
            brightness = try #require(body["value"] as? Int)
            return [:]
        case ("GET", "led/color"):
            return color.merging(["hue": 0, "saturation": 0, "value": 0]) { a, _ in a }
        case ("POST", "led/color"):
            color = try #require(body as? [String: Int])
            return [:]
        case ("GET", "led/effects"):
            return ["effects_number": 5, "unique_ids": (1...5).map { "EFFECT-\($0)" }]
        case ("GET", "led/effects/current"):
            return [currentEffectKey: effectID, "unique_id": "EFFECT-\(effectID + 1)"]
        case ("POST", "led/effects/current"):
            effectID = try #require(body["effect_id"] as? Int)
            return [:]
        case ("POST", "device_name"):
            name = try #require(body["name"] as? String)
            return [:]
        case ("GET", "movies"):
            return ["movies": movies, "available_frames": availableFrames, "max_capacity": 200, "max": maxMovies]
        case ("POST", "movies/current"):
            movieID = try #require(body["id"] as? Int)
            return [:]
        case ("POST", "movies/new"):
            pendingMovie = body
            return [:]
        case ("POST", "movies/full"):
            var movie = try #require(pendingMovie)
            let frames = try #require(movie["frames_number"] as? Int)
            let size = try #require(movie["leds_per_frame"] as? Int) * 3 * frames
            #expect(request.body?.count == size && request.contentType == "application/octet-stream")
            movie["id"] = movies.count
            movies.append(movie)
            uploads.append(request.body ?? Data())
            availableFrames -= frames
            pendingMovie = nil
            return [:]
        case ("POST", "led/layout/full"):
            layout = try JSONDecoder().decode(Layout.self, from: try #require(request.body))
            return ["parsed_coordinates": layout.coordinates.count]
        case ("GET", "led/layout/full"):
            let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(layout)) as? [String: Any]
            return encoded
        default:
            return nil
        }
    }
}
