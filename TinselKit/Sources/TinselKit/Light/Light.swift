import Foundation

/// One Twinkly light's local `/xled/v1` API.
public actor Light {
    public nonisolated let host: String
    private let transport: any LightTransport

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

    private func send<Reply: Decodable>(
        _ method: String, _ path: String, body: Data? = nil, contentType: String = "application/json",
        token: String?
    ) async throws -> Reply {
        let request = LightRequest(method: method, path: path, body: body, contentType: contentType, token: token)
        let response = try await transport.send(request, to: host)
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

private struct CodeReply: Decodable {
    var code: Int
}

private struct FirmwareReply: Decodable {
    var version: String
}
