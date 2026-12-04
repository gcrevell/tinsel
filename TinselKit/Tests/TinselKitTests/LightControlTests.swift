import Foundation
import Testing
@testable import TinselKit

struct LightControlTests {
    let fake = FakeLight()
    var light: Light { Light(host: "fake", transport: fake) }

    @Test func readsTheModeAndTheMoviePlaying() async throws {
        let state = try await light.mode()
        #expect(state == ModeState(mode: .movie, movieID: 0, movieName: "Glow"))
    }

    @Test func turnsOff() async throws {
        try await light.setMode(.off)
        #expect(await fake.mode == "off")
        #expect(try await light.mode().movieID == nil)
    }

    @Test func readsFullBrightnessWhenDimmingIsOff() async throws {
        #expect(try await light.brightness() == 100)
    }

    @Test func setsBrightnessWithinZeroToAHundred() async throws {
        let light = light
        try await light.setBrightness(40)
        #expect(try await light.brightness() == 40)
        try await light.setBrightness(140)
        #expect(await fake.brightness == 100)
    }

    @Test func showsAColor() async throws {
        let light = light
        let warmWhite = RGB(red: 255, green: 180, blue: 100)
        try await light.showColor(warmWhite)
        #expect(try await light.color() == warmWhite)
        #expect(await fake.mode == "color")
    }

    @Test func playsAnEffect() async throws {
        let light = light
        #expect(try await light.effectCount() == 5)
        try await light.playEffect(3)
        #expect(await fake.effectID == 3)
        #expect(await fake.mode == "effect")
    }

    @Test func readsWhichEffectIsPlayingOnlyInEffectMode() async throws {
        let light = light
        #expect(try await light.status().effectID == nil)
        #expect(await !fake.calls.contains("GET led/effects/current"))
        try await light.playEffect(2)
        #expect(try await light.status().effectID == 2)
    }

    @Test func readsWhichEffectIsSetOnOlderFirmware() async throws {
        let light = light
        try await light.playEffect(2)
        await fake.set(currentEffectKey: "effect_id")
        #expect(try await light.currentEffect() == 2)
        await fake.set(currentEffectKey: "id")
        await #expect(throws: LightError("fake answered led/effects/current without preset_id or effect_id")) {
            try await light.currentEffect()
        }
    }

    @Test func readsHowALightIsSetThatWontSayWhichEffectIsPlaying() async throws {
        let light = light
        try await light.playEffect(2)
        await fake.answer("led/effects/current", status: 404)
        let status = try await light.status()
        #expect(status.mode.mode == .effect)
        #expect(status.effectID == nil)
    }

    @Test func renames() async throws {
        try await light.rename(to: "Porch")
        #expect(await fake.name == "Porch")
    }

    @Test func refusesANameLongerThanTheLightKeeps() async throws {
        let name = String(repeating: "a", count: 33)
        await #expect(throws: LightError("A light's name needs 1 to 32 characters, not 33")) {
            try await light.rename(to: name)
        }
        #expect(await fake.name == "Tree")
    }
}

extension LightControlTests {
    @Test func readsHowTheLightIsSet() async throws {
        let light = light
        try await light.setBrightness(60)
        #expect(try await light.status()
            == LightStatus(mode: ModeState(mode: .movie, movieID: 0, movieName: "Glow"), brightness: 60, color: RGB(red: 0, green: 0, blue: 0)))
        #expect(await fake.logins == 1)
    }
}
