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

/// Sees each lit LED of the group as a square of its color on a grid, four to a row. It waits for a frame sent after
/// it was asked, so it needs no time to settle.
final class GridCamera: MappingCamera {
    let shown: ShownFrames
    let hosts: [String]
    let failing: Int?
    let taken = Mutex(0)
    let settle = Duration.zero
    let fieldOfView = 60.0

    init(shown: ShownFrames, hosts: [String], failingOn photo: Int? = nil) {
        (self.shown, self.hosts, failing) = (shown, hosts, photo)
    }

    static func center(of led: Int) -> (x: Int, y: Int) { (4 + led % 4 * 7, 4 + led / 4 * 7) }

    func photo(scan: Int) async throws -> Photo {
        let number = taken.withLock { $0 += 1; return $0 }
        if number == failing { throw LightError("The camera stopped") }
        let before = hosts.map(shown.count)
        while zip(hosts, before).contains(where: { shown.count($0) < $1 + 2 }) {
            try await Task.sleep(for: .milliseconds(2))
        }
        let bytes = hosts.flatMap { host in shown.frames.withLock { $0[host]!.bytes } }
        var pixels = [UInt8](repeating: 10, count: 32 * 32 * 3)
        for led in 0..<bytes.count / 3 {
            let (x, y) = Self.center(of: led)
            for dy in -1...1 {
                for dx in -1...1 {
                    for channel in 0..<3 { pixels[((y + dy) * 32 + x + dx) * 3 + channel] = UInt8(min(255, 10 + Int(bytes[led * 3 + channel]) * 3 / 2)) }
                }
            }
        }
        return Photo(width: 32, height: 32, pixels: pixels)
    }
}

@MainActor
struct MappingCaptureTests {
    let first = FakeLight()
    let second = FakeLight()
    let tree = SavedGroup(name: "Tree", lightIDs: ["first", "second"])
    let shown = ShownFrames()
    let file = LibraryFile(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"))

    func model() async throws -> AppModel {
        let lights = FakeLights(lights: ["first": first, "second": second])
        let model = AppModel(file: file, transport: Cancelable(lights: lights), packets: { [shown] in shown })
        try await model.addLight(host: "first")
        try await model.addLight(host: "second")
        try model.save(tree)
        return model
    }

    @Test func findsEachLEDOfAGroupFromTheColorsItFlashes() async throws {
        let model = try await model()
        var photographed: [[Int]] = []
        let view = try await model.capture(
            .group(tree.id), scan: 1, with: GridCamera(shown: shown, hosts: ["first", "second"])
        ) { photographed.append([$0, $1]) }
        #expect(view.center == 0.5)
        #expect(abs(view.focalLength - 0.5 / tan(.pi / 6)) < 1e-9)
        #expect(photographed == (1...9).map { [$0, 9] })
        for (led, spot) in view.spots.enumerated() {
            let (x, y) = GridCamera.center(of: led)
            #expect(abs(spot!.x - (Double(x) + 0.5) / 32) < 0.001, "LED \(led)")
            #expect(abs(spot!.y - (Double(y) + 0.5) / 32) < 0.001, "LED \(led)")
        }
        #expect(await first.mode == "rt")
        try await model.endMapping()
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func remembersWhatTheLightsPlayedBeforeTheFirstScan() async throws {
        let model = try await model()
        await first.set(mode: "effect")
        let camera = GridCamera(shown: shown, hosts: ["first", "second"])
        let view = try await model.capture(.group(tree.id), scan: 0, with: camera)
        try await model.showUnmapped(.group(tree.id), after: [view])
        _ = try await model.capture(.group(tree.id), scan: 1, with: camera)
        try await model.endMapping()
        #expect(await first.mode == "effect")
        #expect(await second.mode == "movie")
    }

    @Test func lightsTheLEDsNoScanFoundInRed() async throws {
        let model = try await model()
        let grid = (0..<8).map { Spot(x: Double($0 % 4) / 10, y: Double($0 / 4) / 10) }
        var near = MappingView(focalLength: 1, center: 0.5, spots: grid)
        var aside = MappingView(focalLength: 1, center: 0.5, spots: grid)
        near.spots[1] = nil
        (near.spots[6], aside.spots[6]) = (nil, nil)
        try await model.showUnmapped(.group(tree.id), after: [near, aside])
        while shown.count("first") == 0 || shown.count("second") == 0 { try await Task.sleep(for: .milliseconds(2)) }
        let (off, red): ([UInt8], [UInt8]) = ([0, 0, 0], [255, 0, 0])
        #expect(shown.frames.withLock { $0["first"]!.bytes } == off + off + off + off)
        #expect(shown.frames.withLock { $0["second"]!.bytes } == off + off + red + off)
        #expect(await first.mode == "rt")
        try await model.endMapping()
        #expect(await first.mode == "movie")
    }

    @Test func startsNoLightingOnceCanceled() async throws {
        let model = try await model()
        let lighting = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await model.showUnmapped(.group(tree.id), after: [])
        }
        await #expect(throws: CancellationError.self) { try await lighting.value }
        #expect(model.mapping == nil)
        #expect(await first.mode == "movie")
    }

    @Test func lightsEveryLEDBeforeTheFirstScan() async throws {
        let model = try await model()
        try await model.showUnmapped(.group(tree.id), after: [])
        while shown.count("first") == 0 { try await Task.sleep(for: .milliseconds(2)) }
        #expect(shown.frames.withLock { $0["first"]!.bytes } == Array([[UInt8]](repeating: [255, 0, 0], count: 4).joined()))
        try await model.endMapping()
    }

    @Test func waitsForProgressBeforeTheNextPhoto() async throws {
        let model = try await model()
        let camera = GridCamera(shown: shown, hosts: ["first", "second"])
        var photosWhileWaiting: [Int] = []
        _ = try await model.capture(.group(tree.id), scan: 0, with: camera) { _, _ in
            let before = camera.taken.withLock { $0 }
            try? await Task.sleep(for: .milliseconds(20))
            photosWhileWaiting.append(camera.taken.withLock { $0 } - before)
        }
        #expect(photosWhileWaiting == Array(repeating: 0, count: 9))
    }

    @Test func putsTheLightsBackAfterTheCameraFails() async throws {
        let model = try await model()
        let camera = GridCamera(shown: shown, hosts: ["first", "second"], failingOn: 3)
        await #expect(throws: LightError("The camera stopped")) {
            try await model.capture(.group(tree.id), scan: 0, with: camera)
        }
        try await model.endMapping()
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func putsTheLightsBackAfterACanceledScan() async throws {
        let model = try await model()
        let camera = GridCamera(shown: shown, hosts: ["first", "second"])
        let capturing = Task {
            try await model.capture(.group(tree.id), scan: 0, with: camera) { taken, _ in
                if taken == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        await #expect(throws: CancellationError.self) { try await capturing.value }
        try await model.endMapping()
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func stopsWhenThePhotosTurnPartwayThroughAScan() async throws {
        let model = try await model()
        await #expect(throws: LightError("The camera turned partway through the scan. Hold it the same way, then try again.")) {
            try await model.capture(.group(tree.id), scan: 0, with: TurningCamera())
        }
        try await model.endMapping()
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func savesEachLightItsShareOfAFlatMap() async throws {
        let model = try await model()
        await model.loadLayouts()
        let old = ["first": await first.layout, "second": await second.layout]
        let views = spiralViews
        try await model.saveLayout(try await model.layout(from: views, for: .group(tree.id)), for: .group(tree.id))
        let map = try Mapping.layout(from: views, wires: [4, 4]).points
        #expect(await first.layout == Layout(source: "2d", synthesized: false, coordinates: Array(map[..<4])))
        #expect(await second.layout == Layout(source: "2d", synthesized: false, coordinates: Array(map[4...])))
        #expect(model.layouts["first"] == (await first.layout))
        #expect(model.layouts["second"] == (await second.layout))
        #expect(model.library.oldLayouts == old)
        #expect(try file.load().oldLayouts == old)
    }

    @Test func forgetsTheOldLayoutOfALightItRemoves() async throws {
        let model = try await model()
        try await model.saveLayout(try await model.layout(from: spiralViews, for: .group(tree.id)), for: .group(tree.id))
        model.removeLight("first")
        #expect(model.library.oldLayouts.keys.sorted() == ["second"])
    }

    @Test func restoresTheOldLayoutAndKeepsTheMapToRestoreAgain() async throws {
        let model = try await model()
        let target = Target.group(tree.id)
        #expect(!model.hasOldLayout(target))
        let old = [await first.layout, await second.layout]
        try await model.saveLayout(try await model.layout(from: spiralViews, for: target), for: target)
        let mapped = [await first.layout, await second.layout]
        #expect(model.hasOldLayout(target))
        try await model.restoreOldLayout(for: target)
        #expect([await first.layout, await second.layout].map(\.coordinates) == old.map(\.coordinates))
        #expect(model.layouts["first"]?.coordinates == old[0].coordinates)
        #expect(model.library.oldLayouts == ["first": mapped[0], "second": mapped[1]])
        try await model.restoreOldLayout(for: target)
        #expect([await first.layout, await second.layout] == mapped)
    }

    @Test func keepsTheOldLayoutWhenRestoringFails() async throws {
        let model = try await model()
        let target = Target.group(tree.id)
        let old = [await first.layout, await second.layout]
        try await model.saveLayout(try await model.layout(from: spiralViews, for: target), for: target)
        let kept = model.library.oldLayouts
        await second.answer("POST led/layout/full", status: 500)
        await #expect(throws: (any Error).self) { try await model.restoreOldLayout(for: target) }
        #expect(model.library.oldLayouts == kept)
        await second.answer("POST led/layout/full", status: nil)
        try await model.restoreOldLayout(for: target)
        #expect([await first.layout, await second.layout].map(\.coordinates) == old.map(\.coordinates))
    }

    @Test func restoresNothingWhenALightWasNeverMapped() async throws {
        let model = try await model()
        let before = await first.layout
        await #expect(throws: LightError.self) { try await model.restoreOldLayout(for: .group(tree.id)) }
        #expect(await first.layout == before)
    }

    /// The tree's 8 LEDs in a spiral, seen from in front.
    var spiralViews: [MappingView] {
        let center = Double(DemoCamera.width) / 2 / Double(DemoCamera.height)
        let spots = DemoLights.spiral(count: 8, turn: 0).map { DemoCamera.spot(of: $0, from: DemoCamera.pose(scan: 0)) }
        return [MappingView(focalLength: DemoCamera.focalLength, center: center, spots: spots)]
    }
}

/// Takes its first photo the long way up, and the rest across.
final class TurningCamera: MappingCamera {
    let taken = Mutex(0)
    let settle = Duration.zero
    let fieldOfView = 60.0

    func photo(scan: Int) async throws -> Photo {
        let first = taken.withLock { $0 += 1; return $0 == 1 }
        return Photo(width: first ? 2 : 4, height: first ? 4 : 2, pixels: Array(repeating: 10, count: 24))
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
