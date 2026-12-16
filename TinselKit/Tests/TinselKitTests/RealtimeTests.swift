import Foundation
import Testing
@testable import TinselKit

struct RealtimeTests {
    let token = Data("tok00001".utf8)

    @Test func splitsAFrameIntoNumberedPackets() {
        let frame = (0..<1200).map { UInt8($0 % 256) }
        let packets = Realtime.packets(for: frame, token: token)
        #expect(packets.map(\.count) == [912, 312])
        for (number, packet) in packets.enumerated() {
            #expect(packet.prefix(12) == Data([3]) + token + Data([0, 0, UInt8(number)]))
        }
        #expect(Array(packets[0].dropFirst(12) + packets[1].dropFirst(12)) == frame)
    }

    @Test func putsAnEmptyWhiteByteBeforeEachLED() {
        #expect(Realtime.rgbw([1, 2, 3, 4, 5, 6]) == [0, 1, 2, 3, 0, 4, 5, 6])
    }

    @Test func readsTheTokensBytes() async throws {
        let light = Light(host: "127.0.0.1:8080", transport: FakeLight())
        #expect(try await light.realtimeToken() == token)
        #expect(light.address == "127.0.0.1")
    }

    @Test func sendsPacketsOverUDP() throws {
        let receiver = try UDPReceiver()
        try UDPSocket().send(Data([3, 1, 4]), to: "127.0.0.1", port: receiver.port)
        #expect(try receiver.receive() == Data([3, 1, 4]))
    }

    @Test func refusesAHostName() {
        #expect(throws: LightError("“tree.local” isn't an IPv4 address. Use one like 10.0.0.21.")) {
            try UDPSocket().send(Data([3]), to: "tree.local", port: Realtime.port)
        }
    }
}

final class UDPReceiver {
    let descriptor = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    private(set) var port: UInt16 = 0

    init() throws {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        try withUnsafeMutablePointer(to: &address) {
            try $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                try #require(bind(descriptor, $0, length) == 0)
                try #require(getsockname(descriptor, $0, &length) == 0)
            }
        }
        port = UInt16(bigEndian: address.sin_port)
        var timeout = timeval(tv_sec: 10, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    }

    deinit {
        close(descriptor)
    }

    /// Answers the next packet's sender with `reply`, as a light answers a discovery probe.
    func answerNext(with reply: Data) throws {
        var buffer = [UInt8](repeating: 0, count: 2048)
        var sender = sockaddr_storage()
        var length = socklen_t(MemoryLayout<sockaddr_storage>.size)
        try withUnsafeMutablePointer(to: &sender) { storage in
            try storage.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                try #require(recvfrom(descriptor, &buffer, buffer.count, 0, address, &length) >= 0, "No probe arrived")
                _ = reply.withUnsafeBytes { bytes in
                    sendto(descriptor, bytes.baseAddress, bytes.count, 0, address, length)
                }
            }
        }
    }

    func receive() throws -> Data {
        var buffer = [UInt8](repeating: 0, count: 2048)
        let count = recv(descriptor, &buffer, buffer.count, 0)
        try #require(count >= 0, "Nothing arrived over UDP")
        return Data(buffer.prefix(count))
    }
}
