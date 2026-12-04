import Testing
@testable import TinselKit

struct StatusSummaryTests {
    func status(_ mode: LightMode, movie: String? = nil, color: RGB = .warmWhite) -> LightStatus {
        LightStatus(mode: ModeState(mode: mode, movieName: movie), brightness: 50, color: color)
    }

    @Test func namesTheMovieThatsPlaying() {
        #expect(status(.movie, movie: "Glow").summary == "Glow")
        #expect(status(.movie, movie: "").summary == "Movie")
        #expect(status(.movie).summary == "Movie")
    }

    @Test func callsWarmWhiteByName() {
        #expect(status(.color).summary == "Warm white")
        #expect(status(.color, color: RGB(red: 255, green: 0, blue: 0)).summary == "Colour")
    }

    @Test func namesEachOtherMode() {
        #expect(status(.effect).summary == "Effect")
        #expect(status(.playlist).summary == "Playlist")
        #expect(status(.realtime).summary == "Live")
        #expect(status(.demo).summary == "Demo")
    }

    @Test func canTurnOnOrOffOnlyOnceEveryLightHasAnswered() {
        #expect(TargetState.on(status(.effect)).canTurnOnOrOff && TargetState.on(status(.effect)).isOn)
        #expect(TargetState.off.canTurnOnOrOff && !TargetState.off.isOn)
        #expect(!TargetState.unknown.canTurnOnOrOff)
        #expect(!TargetState.offline("No reply").canTurnOnOrOff)
    }
}
