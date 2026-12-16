import Testing
@testable import TinselKit

struct FlashCodeTests {
    @Test(arguments: [1, 2, 200, 800, 2187])
    func givesEachLEDItsOwnCode(ledCount: Int) {
        let code = FlashCode(ledCount: ledCount)
        for led in 0..<ledCount {
            #expect(code.led(for: code.code(of: led)) == led)
        }
    }

    @Test func takesAFrameForEachDigitAndThreeToCheckThem() {
        let lengths = [1, 3, 4, 200, 243, 244, 800, 59049].map { FlashCode(ledCount: $0).length }
        #expect(lengths == [4, 4, 5, 8, 8, 9, 10, 13])
    }

    @Test func readsNoLEDFromACodeWithOneOrTwoFramesWrong() {
        let code = FlashCode(ledCount: 243)
        var misread: [[Int]] = []
        for led in 0..<243 {
            for first in 0..<code.length {
                for a in 1...2 {
                    var once = code.code(of: led)
                    once[first] = (once[first] + a) % 3
                    if code.led(for: once) != nil { misread.append(once) }
                    for second in first + 1..<code.length {
                        for b in 1...2 {
                            var twice = once
                            twice[second] = (twice[second] + b) % 3
                            if code.led(for: twice) != nil { misread.append(twice) }
                        }
                    }
                }
            }
        }
        #expect(misread.isEmpty)
    }

    @Test func readsNoLEDPastTheLast() {
        let code = FlashCode(ledCount: 200)
        #expect(code.led(for: FlashCode(ledCount: 243).code(of: 210)) == nil)
        #expect(code.led(for: [0, 0, 0]) == nil)
    }

    @Test func lightsEveryLEDOffThenRedGreenAndBlueThenEachFrameOfItsCode() {
        let code = FlashCode(ledCount: 5)
        let frames = code.frames(level: 90)
        #expect(frames.count == code.photoCount)
        #expect(frames[0] == [UInt8](repeating: 0, count: 15))
        #expect(frames[1] == Array([[UInt8]](repeating: [90, 0, 0], count: 5).joined()))
        #expect(frames[2] == Array([[UInt8]](repeating: [0, 90, 0], count: 5).joined()))
        #expect(frames[3] == Array([[UInt8]](repeating: [0, 0, 90], count: 5).joined()))
        let colors: [[UInt8]] = [[90, 0, 0], [0, 90, 0], [0, 0, 90]]
        for frame in 0..<code.length {
            #expect(frames[4 + frame] == (0..<5).flatMap { colors[code.code(of: $0)[frame]] })
        }
    }
}
