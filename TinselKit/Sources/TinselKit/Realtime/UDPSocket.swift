import Foundation

/// Sends UDP packets to lights.
public protocol PacketSender: Sendable {
    func send(_ packet: Data, to host: String, port: UInt16) throws
}

/// An IPv4 UDP socket.
public final class UDPSocket: PacketSender {
    private let descriptor: Int32

    public init(broadcast: Bool = false) throws {
        descriptor = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard descriptor >= 0 else {
            throw LightError("Couldn't open a UDP socket: \(String(cString: strerror(errno)))")
        }
        var on: Int32 = 1
        if broadcast {
            setsockopt(descriptor, SOL_SOCKET, SO_BROADCAST, &on, socklen_t(MemoryLayout<Int32>.size))
        }
    }

    deinit {
        close(descriptor)
    }

    public func send(_ packet: Data, to host: String, port: UInt16) throws {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        guard inet_pton(AF_INET, host, &address.sin_addr) == 1 else {
            throw LightError("“\(host)” isn't an IPv4 address. Use one like 10.0.0.21.")
        }
        let sent = packet.withUnsafeBytes { bytes in
            withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    sendto(descriptor, bytes.baseAddress, bytes.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        guard sent == packet.count else {
            throw LightError("Couldn't send to \(host): \(String(cString: strerror(errno)))")
        }
    }

    /// The next packet and who sent it, or nil if none arrives in time.
    public func receive(timeout: Duration) -> (packet: Data, sender: String)? {
        var poller = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
        let milliseconds = Int32(timeout.components.seconds * 1000 + timeout.components.attoseconds / 1_000_000_000_000_000)
        guard poll(&poller, 1, milliseconds) > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: 2048)
        var address = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let count = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                recvfrom(descriptor, &buffer, buffer.count, 0, $0, &length)
            }
        }
        guard count >= 0 else { return nil }
        let sender = withUnsafeBytes(of: address.sin_addr) { $0.map(String.init).joined(separator: ".") }
        return (Data(buffer.prefix(count)), sender)
    }
}
