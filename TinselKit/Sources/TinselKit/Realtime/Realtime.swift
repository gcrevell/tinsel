import Foundation

public enum Realtime {
    public static let port: UInt16 = 7777
    static let fragmentSize = 900

    /// Version 3 packets for one frame: 3, the 8-byte token, two zero bytes, the fragment's number, then its bytes.
    public static func packets(for frame: [UInt8], token: Data) -> [Data] {
        stride(from: 0, to: frame.count, by: fragmentSize).enumerated().map { number, start in
            var packet = Data([3]) + token + Data([0, 0, UInt8(number)])
            packet.append(contentsOf: frame[start..<min(start + fragmentSize, frame.count)])
            return packet
        }
    }

    /// RGBW lights take 4 bytes for each LED, white first. White stays off.
    public static func rgbw(_ rgb: [UInt8]) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(rgb.count / 3 * 4)
        for start in stride(from: 0, to: rgb.count - 2, by: 3) {
            bytes += [0, rgb[start], rgb[start + 1], rgb[start + 2]]
        }
        return bytes
    }
}

extension Light {
    /// The address without any port, which realtime packets go to.
    public nonisolated var address: String {
        String(host.split(separator: ":").first ?? "")
    }

    /// The sign-in token's 8 bytes, which every realtime packet carries.
    public func realtimeToken() async throws -> Data {
        let token = try await currentToken()
        guard let bytes = Data(base64Encoded: token), bytes.count == 8 else {
            throw LightError("\(host) gave a sign-in token that isn't 8 bytes of base64, so it can't take realtime frames")
        }
        return bytes
    }
}
