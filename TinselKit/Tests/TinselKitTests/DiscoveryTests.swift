import Foundation
import Testing
@testable import TinselKit

struct DiscoveryTests {
    let reply = Data([21, 0, 0, 10]) + Data("OKTwinkly_ABC123".utf8) + Data([0])

    @Test func readsTheAddressAndNameFromAReply() {
        #expect(Discovery.parse(reply) == DiscoveredLight(address: "10.0.0.21", name: "Twinkly_ABC123"))
    }

    @Test func ignoresAnythingElse() {
        #expect(Discovery.parse(Data("hello".utf8)) == nil)
        #expect(Discovery.parse(Data([21, 0, 0, 10]) + Data("NO".utf8)) == nil)
    }

    @Test func findsALightThatAnswers() async throws {
        let light = try UDPReceiver()
        let port = light.port
        async let found = Discovery.find(in: ["127.0.0.1"], port: port, timeout: .milliseconds(500))
        try light.answerNext(with: reply)
        #expect(try await found == [DiscoveredLight(address: "10.0.0.21", name: "Twinkly_ABC123")])
    }

    @Test func listsTheOtherAddressesNearby() {
        let hosts = Discovery.nearbyHosts()
        #expect(hosts.isEmpty || hosts.count == 253)
    }
}
