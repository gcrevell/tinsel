import Foundation
import Testing
@testable import TinselKit

struct LightTests {
    let fake = FakeLight()
    var light: Light { Light(host: "fake", transport: fake) }

    @Test func failsWithTheCodeTheLightAnswers() async throws {
        await fake.answer("gestalt", code: 1103)
        await #expect(throws: LightError("fake answered gestalt with code 1103")) {
            try await light.gestalt()
        }
    }

    @Test func failsWithTheHTTPStatusTheLightAnswers() async throws {
        await fake.answer("gestalt", status: 500)
        await #expect(throws: LightError("fake answered gestalt with HTTP status 500")) {
            try await light.gestalt()
        }
    }

    @Test func readsGestalt() async throws {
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
}
