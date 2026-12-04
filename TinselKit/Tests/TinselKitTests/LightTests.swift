import Foundation
import Testing
@testable import TinselKit

struct LightTests {
    let fake = FakeLight()
    var light: Light { Light(host: "fake", transport: fake) }

    @Test func signsInOnceAndSendsItsToken() async throws {
        let light = light
        _ = try await light.layout()
        _ = try await light.layout()
        #expect(await fake.logins == 1)
        #expect(await fake.calls == ["POST login", "POST verify", "GET led/layout/full", "GET led/layout/full"])
        #expect(await fake.challenges.map(\.count) == [32])
    }

    @Test func signsInAgainWhenItsTokenExpires() async throws {
        let light = light
        _ = try await light.layout()
        await fake.expireToken()
        _ = try await light.layout()
        #expect(await fake.logins == 2)
        #expect(await fake.calls.suffix(4) == ["GET led/layout/full", "POST login", "POST verify", "GET led/layout/full"])
    }

    @Test func callsAtTheSameTimeShareOneSignIn() async throws {
        let light = light
        async let first = light.layout()
        async let second = light.layout()
        _ = try await (first, second)
        #expect(await fake.logins == 1)
    }

    @Test func failsWithTheCodeTheLightAnswers() async throws {
        await fake.answer("led/layout/full", code: 1103)
        await #expect(throws: LightError("fake answered led/layout/full with code 1103")) {
            try await light.layout()
        }
    }

    @Test func failsWithTheHTTPStatusTheLightAnswers() async throws {
        await fake.answer("gestalt", status: 500)
        await #expect(throws: LightError("fake answered gestalt with HTTP status 500")) {
            try await light.gestalt()
        }
    }

    @Test func readsGestaltWithoutSigningIn() async throws {
        let gestalt = try await light.gestalt()
        #expect(gestalt.deviceName == "Tree")
        #expect(gestalt.ledCount == 4)
        #expect(gestalt.bytesPerLED == 3)
        #expect(await fake.calls == ["GET gestalt"])
    }

    @Test func countsFourBytesForRGBWLights() async throws {
        await fake.set(ledProfile: "RGBW")
        #expect(try await light.gestalt().bytesPerLED == 4)
    }

    @Test func readsTheFirmwareVersion() async throws {
        #expect(try await light.firmwareVersion() == "2.8.15")
    }

    @Test func readsTheLayout() async throws {
        let layout = try await light.layout()
        #expect(layout.source == "3d")
        #expect(layout.coordinates.map(\.x) == [0, 0.25, 0.5, 0.75])
    }
}
