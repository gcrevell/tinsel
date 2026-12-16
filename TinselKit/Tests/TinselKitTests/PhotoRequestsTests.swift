import Foundation
import Testing
@testable import TinselKit

struct PhotoRequestsTests {
    func frame(_ value: UInt8) -> Photo { Photo(width: 1, height: 1, pixels: [value, value, value]) }

    @Test func answersWithTheFirstFrameTakenAfterTheRequest() async throws {
        let requests = PhotoRequests()
        let photo = Task { try await requests.photo(after: 2) }
        var made: [UInt8] = []
        for time in stride(from: 1.0, through: 3, by: 0.5) {
            try await Task.sleep(for: .milliseconds(20))
            requests.deliver(frameAt: time) {
                made.append(UInt8(time * 10))
                return frame(UInt8(time * 10))
            }
        }
        #expect(try await photo.value.pixels == [20, 20, 20])
        #expect(made == [20])
    }

    @Test func stopsWaitingWhenCanceled() async throws {
        let requests = PhotoRequests()
        let photo = Task { try await requests.photo(after: 0) }
        try await Task.sleep(for: .milliseconds(20))
        photo.cancel()
        await #expect(throws: CancellationError.self) { try await photo.value }
        requests.deliver(frameAt: 1) { Issue.record("Nobody was waiting"); return frame(0) }
    }

    @Test func givesUpWhenNoFrameComes() async throws {
        let requests = PhotoRequests(timeout: .milliseconds(50))
        await #expect(throws: LightError("The camera stopped sending pictures. Keep Tinsel open while mapping, then try again.")) {
            try await requests.photo(after: 0)
        }
    }
}
