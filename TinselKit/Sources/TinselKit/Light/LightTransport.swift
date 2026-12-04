import Foundation

public struct LightError: Error, LocalizedError, Equatable, Sendable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var errorDescription: String? { message }
}

public struct LightRequest: Sendable, Equatable {
    public var method: String
    public var path: String
    public var body: Data?
    public var contentType: String
    public var token: String?
}

public struct LightResponse: Sendable {
    public var status: Int
    public var body: Data

    public init(status: Int, body: Data) {
        self.status = status
        self.body = body
    }
}

public protocol LightTransport: Sendable {
    func send(_ request: LightRequest, to host: String) async throws -> LightResponse
}

public struct HTTPLightTransport: LightTransport {
    private static let session = URLSession(configuration: .ephemeral)
    public var timeout: TimeInterval

    public init(timeout: TimeInterval = 10) {
        self.timeout = timeout
    }

    public func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        guard let url = URL(string: "http://\(host)/xled/v1/\(request.path)") else {
            throw LightError("“\(host)” isn't a light address. Use an IP address like 10.0.0.21.")
        }
        var urlRequest = URLRequest(url: url, timeoutInterval: timeout)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        if request.body != nil {
            urlRequest.setValue(request.contentType, forHTTPHeaderField: "Content-Type")
        }
        if let token = request.token {
            urlRequest.setValue(token, forHTTPHeaderField: "X-Auth-Token")
        }
        let (data, response) = try await Self.session.data(for: urlRequest)
        return LightResponse(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data)
    }
}
