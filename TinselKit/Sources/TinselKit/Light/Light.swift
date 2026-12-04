import Foundation

/// One Twinkly light's local `/xled/v1` API. Signing in ends any other app's session on the light.
public actor Light {
    public nonisolated let host: String
    private let transport: any LightTransport
    private var token: String?
    private var signingIn: Task<String, any Error>?

    public init(host: String, transport: any LightTransport = HTTPLightTransport()) {
        self.host = host
        self.transport = transport
    }

    public func gestalt() async throws -> Gestalt {
        try await send("GET", "gestalt", token: nil)
    }

    public func firmwareVersion() async throws -> String {
        let reply: FirmwareReply = try await send("GET", "fw/version", token: nil)
        return reply.version
    }

    public func layout() async throws -> Layout {
        try await call("GET", "led/layout/full")
    }

    public func login() async throws {
        token = nil
        _ = try await currentToken()
    }

    func call<Reply: Decodable>(
        _ method: String, _ path: String, body: Data? = nil, contentType: String = "application/json"
    ) async throws -> Reply {
        let used = try await currentToken()
        do {
            return try await send(method, path, body: body, contentType: contentType, token: used)
        } catch is Unauthorized {
            if token == used { token = nil }
            return try await send(method, path, body: body, contentType: contentType, token: currentToken())
        }
    }

    func call<Reply: Decodable>(_ method: String, _ path: String, json: some Encodable) async throws -> Reply {
        try await call(method, path, body: JSONEncoder().encode(json))
    }

    private func currentToken() async throws -> String {
        if let token { return token }
        if let signingIn { return try await signingIn.value }
        let task = Task { try await requestToken() }
        signingIn = task
        defer { signingIn = nil }
        let fresh = try await task.value
        token = fresh
        return fresh
    }

    private func requestToken() async throws -> String {
        let challenge = Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }).base64EncodedString()
        let login: LoginReply = try await send(
            "POST", "login", body: JSONEncoder().encode(["challenge": challenge]), token: nil)
        let _: Empty = try await send(
            "POST", "verify", body: JSONEncoder().encode(["challenge-response": login.challengeResponse]),
            token: login.authenticationToken)
        return login.authenticationToken
    }

    private func send<Reply: Decodable>(
        _ method: String, _ path: String, body: Data? = nil, contentType: String = "application/json",
        token: String?
    ) async throws -> Reply {
        let request = LightRequest(method: method, path: path, body: body, contentType: contentType, token: token)
        let response = try await transport.send(request, to: host)
        if response.status == 401 { throw Unauthorized() }
        guard response.status == 200 else {
            throw LightError("\(host) answered \(path) with HTTP status \(response.status)")
        }
        let decoder = JSONDecoder()
        let code = try decoder.decode(CodeReply.self, from: response.body).code
        guard code == 1000 else {
            throw LightError("\(host) answered \(path) with code \(code)")
        }
        return try decoder.decode(Reply.self, from: response.body)
    }
}

private struct Unauthorized: Error {}

struct Empty: Decodable {}

private struct CodeReply: Decodable {
    var code: Int
}

private struct FirmwareReply: Decodable {
    var version: String
}

private struct LoginReply: Decodable {
    var authenticationToken: String
    var challengeResponse: String

    enum CodingKeys: String, CodingKey {
        case authenticationToken = "authentication_token"
        case challengeResponse = "challenge-response"
    }
}
