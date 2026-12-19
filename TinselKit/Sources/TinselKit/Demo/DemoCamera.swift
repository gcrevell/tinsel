import Foundation
import Synchronization

/// The demo's realtime frames, kept so its camera can see which LEDs are lit.
final class DemoFrames: PacketSender {
    private let sent = Mutex<[String: (frame: [UInt8], packets: Int)]>([:])

    func send(_ packet: Data, to host: String, port: UInt16) {
        let fragment = Array(packet.dropFirst(12))
        let start = Int(packet[packet.startIndex + 11]) * Realtime.fragmentSize
        sent.withLock { sent in
            var light = sent[host] ?? ([], 0)
            if light.frame.count < start + fragment.count {
                light.frame += repeatElement(0, count: start + fragment.count - light.frame.count)
            }
            light.frame.replaceSubrange(start..<start + fragment.count, with: fragment)
            light.packets += 1
            sent[host] = light
        }
    }

    func packets(to host: String) -> Int { sent.withLock { $0[host]?.packets ?? 0 } }
    func frame(of host: String) -> [UInt8] { sent.withLock { $0[host]?.frame ?? [] } }
}

/// Stands in for the camera in the demo. It sees where the demo lights really are from each side of the tree,
/// with each LED as bright as the last frame its light was sent, except those on the far side of the tree.
public struct DemoCamera: MappingCamera {
    static let (width, height, scale, ground) = (120, 160, 54.0, 110.0)
    let frames: DemoFrames
    let hosts: [String]
    /// The camera waits for its lights' next frames itself.
    public let settle = Duration.zero

    public func photo(from side: Side) async throws -> LumaImage {
        for (host, sent) in zip(hosts, hosts.map(frames.packets)) {
            let fragments = (DemoLights.places[host, default: []].count * 3 - 1) / Realtime.fragmentSize + 1
            while frames.packets(to: host) < sent + 2 * fragments {
                try await Task.sleep(for: .milliseconds(5))
            }
        }
        return Self.photo(of: Dictionary(uniqueKeysWithValues: hosts.map { ($0, frames.frame(of: $0)) }), from: side)
    }

    /// What the camera sees from `side` while each light shows its frame in `frames`.
    static func photo(of frames: [String: [UInt8]], from side: Side) -> LumaImage {
        var pixels = [UInt8](repeating: 8, count: width * height)
        for (host, frame) in frames {
            for (led, place) in DemoLights.places[host, default: []].enumerated()
            where led * 3 + 2 < frame.count && sees(place, from: side) {
                let glow = frame[led * 3..<led * 3 + 3].max()!
                let at = spot(of: place, from: side)
                let (x, y) = (Int(at.x * Double(height)), Int(at.y * Double(height)))
                for py in max(y - 1, 0)...min(y + 1, height - 1) {
                    for px in max(x - 1, 0)...min(x + 1, width - 1) {
                        pixels[py * width + px] = max(pixels[py * width + px], UInt8(8 + Int(glow) * 7 / 8))
                    }
                }
            }
        }
        return LumaImage(width: width, height: height, pixels: pixels)
    }

    /// Whether `place` is near enough to `side` that the rest of the tree doesn't hide it.
    static func sees(_ place: Layout.Point, from side: Side) -> Bool {
        let angle = Double(side.rawValue) * .pi / 180
        return place.x * sin(angle) + place.z * cos(angle) > -0.3
    }

    /// Where `place` shows up in a photo from `side`, looking straight at the tree.
    static func spot(of place: Layout.Point, from side: Side) -> Spot {
        let angle = Double(side.rawValue) * .pi / 180
        let across = place.x * cos(angle) - place.z * sin(angle)
        return Spot(
            x: (Double(width) / 2 + scale * across) / Double(height),
            y: (ground - scale * place.y) / Double(height))
    }
}

extension AppModel {
    /// The demo's stand-in for the camera, pointed at `target`'s lights, or nil outside the demo.
    public func demoCamera(for target: Target) -> DemoCamera? {
        demoFrames.map { DemoCamera(frames: $0, hosts: members(of: target).map(\.host)) }
    }
}
