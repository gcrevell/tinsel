import Foundation
import Synchronization
import Testing
@testable import TinselKit

/// The last realtime frame each light was sent, and how many packets it has had.
final class ShownFrames: PacketSender {
    let frames = Mutex<[String: (bytes: [UInt8], count: Int)]>([:])

    func send(_ packet: Data, to host: String, port: UInt16) {
        frames.withLock { $0[host] = (Array(packet.dropFirst(12)), ($0[host]?.count ?? 0) + 1) }
    }

    func count(_ host: String) -> Int { frames.withLock { $0[host]?.count ?? 0 } }
}

/// Sees each lit LED of the group as a bright square on a grid, four to a row. It waits for a frame sent after
/// it was asked, so it needs no time to settle.
final class GridCamera: MappingCamera {
    let shown: ShownFrames
    let hosts: [String]
    let failing: Int?
    let taken = Mutex(0)
    let settle = Duration.zero

    init(shown: ShownFrames, hosts: [String], failingOn photo: Int? = nil) {
        (self.shown, self.hosts, failing) = (shown, hosts, photo)
    }

    static func center(of led: Int) -> (x: Int, y: Int) { (4 + led % 4 * 7, 4 + led / 4 * 7) }

    func photo(from side: Side) async throws -> LumaImage {
        let number = taken.withLock { $0 += 1; return $0 }
        if number == failing { throw LightError("The camera stopped") }
        let before = hosts.map(shown.count)
        while zip(hosts, before).contains(where: { shown.count($0) < $1 + 2 }) {
            try await Task.sleep(for: .milliseconds(2))
        }
        let bytes = hosts.flatMap { host in shown.frames.withLock { $0[host]!.bytes } }
        var pixels = [UInt8](repeating: 10, count: 32 * 32)
        for led in 0..<bytes.count / 3 where bytes[led * 3] > 0 {
            let (x, y) = Self.center(of: led)
            for dy in -1...1 { for dx in -1...1 { pixels[(y + dy) * 32 + x + dx] = 210 } }
        }
        return LumaImage(width: 32, height: 32, pixels: pixels)
    }
}

@MainActor
struct MappingCaptureTests {
    let first = FakeLight()
    let second = FakeLight()
    let tree = SavedGroup(name: "Tree", lightIDs: ["first", "second"])
    let shown = ShownFrames()

    func model() async throws -> AppModel {
        let lights = FakeLights(lights: ["first": first, "second": second])
        let model = AppModel(file: nil, transport: Cancelable(lights: lights), packets: { [shown] in shown })
        try await model.addLight(host: "first")
        try await model.addLight(host: "second")
        try model.save(tree)
        return model
    }

    @Test func findsEachLEDOfAGroupFromOneSide() async throws {
        let model = try await model()
        var photographed: [Int] = []
        let view = try await model.capture(
            .group(tree.id), from: .right, with: GridCamera(shown: shown, hosts: ["first", "second"])
        ) { photographed.append($0.spots.count) }
        #expect(view.side == .right)
        #expect(view.center == 0.5)
        #expect(photographed == Array(1...8))
        for (led, spot) in view.spots.enumerated() {
            let (x, y) = GridCamera.center(of: led)
            #expect(abs(spot!.x - (Double(x) + 0.5) / 32) < 0.001, "LED \(led)")
            #expect(abs(spot!.y - (Double(y) + 0.5) / 32) < 0.001, "LED \(led)")
        }
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func putsTheLightsBackWhenTheCameraFails() async throws {
        let model = try await model()
        let camera = GridCamera(shown: shown, hosts: ["first", "second"], failingOn: 3)
        await #expect(throws: LightError("The camera stopped")) {
            try await model.capture(.group(tree.id), from: .front, with: camera)
        }
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func putsTheLightsBackWhenCanceled() async throws {
        let model = try await model()
        let camera = GridCamera(shown: shown, hosts: ["first", "second"])
        let capturing = Task {
            try await model.capture(.group(tree.id), from: .front, with: camera) { view in
                if view.spots.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        await #expect(throws: CancellationError.self) { try await capturing.value }
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }
}

/// Stops answering once the task that asked has been canceled, like URLSession.
struct Cancelable: LightTransport {
    let lights: FakeLights

    func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        try Task.checkCancellation()
        return try await lights.send(request, to: host)
    }
}
