import Foundation
@testable import TinselKit

/// A stand-in for a light's `/xled/v1` API that keeps its state in memory.
actor FakeLight: LightTransport {
    var name = "Tree"
    var ledCount = 4
    var ledProfile = "RGB"
    private(set) var calls: [String] = []
    private var codes: [String: Int] = [:]
    private var statuses: [String: Int] = [:]

    func answer(_ path: String, code: Int) {
        codes[path] = code
    }

    func answer(_ path: String, status: Int) {
        statuses[path] = status
    }

    func set(ledProfile: String) {
        self.ledProfile = ledProfile
    }

    func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        calls.append("\(request.method) \(request.path)")
        if let status = statuses[request.path] {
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
        case ("GET", "gestalt"):
            return ["device_name": name, "number_of_led": ledCount, "led_profile": ledProfile, "product_code": "TWS400STP"]
        case ("GET", "fw/version"):
            return ["version": "2.8.15"]
        default:
            return nil
        }
    }
}
