import Foundation

public struct DiscoveredLight: Hashable, Sendable {
    public var address: String
    public var name: String
}

public enum Discovery {
    public static let port: UInt16 = 5555
    static let probe = Data([1]) + Data("discover".utf8)

    /// A reply is the light's IPv4 address backwards, "OK", then its name and a zero byte.
    public static func parse(_ reply: Data) -> DiscoveredLight? {
        let bytes = [UInt8](reply)
        guard bytes.count > 6, bytes[4...5] == [79, 75] else { return nil }
        let address = bytes[0..<4].reversed().map(String.init).joined(separator: ".")
        let name = String(decoding: bytes[6...].prefix { $0 != 0 }, as: UTF8.self)
        return DiscoveredLight(address: address, name: name)
    }

    /// Asks every address in `hosts`, and the broadcast address, which lights are there.
    /// Without Apple's multicast entitlement iOS drops the broadcast, so the light's own address is what finds it.
    public static func find(
        in hosts: [String], port: UInt16 = port, timeout: Duration = .milliseconds(1500)
    ) async throws -> [DiscoveredLight] {
        let socket = try UDPSocket(broadcast: true)
        try? socket.send(probe, to: "255.255.255.255", port: port)
        for host in hosts {
            try? socket.send(probe, to: host, port: port)
        }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                var found: Set<DiscoveredLight> = []
                let deadline = ContinuousClock.now + timeout
                while true {
                    let left = deadline - .now
                    guard left > .zero, let reply = socket.receive(timeout: left) else { break }
                    if let light = parse(reply.packet) { found.insert(light) }
                }
                continuation.resume(returning: found.sorted { $0.address < $1.address })
            }
        }
    }

    /// The other addresses in the /24 around this device's Wi-Fi or Ethernet address.
    public static func nearbyHosts() -> [String] {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let first = interfaces else { return [] }
        defer { freeifaddrs(interfaces) }
        for interface in sequence(first: first, next: { $0.pointee.ifa_next }).map(\.pointee) {
            guard let address = interface.ifa_addr, address.pointee.sa_family == sa_family_t(AF_INET),
                String(cString: interface.ifa_name).hasPrefix("en")
            else { continue }
            let bytes = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                withUnsafeBytes(of: $0.pointee.sin_addr) { Array($0) }
            }
            guard bytes[0] != 169 else { continue }
            return (1...254).filter { $0 != bytes[3] }.map { "\(bytes[0]).\(bytes[1]).\(bytes[2]).\($0)" }
        }
        return []
    }
}
