import Foundation
import Synchronization
import simd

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

/// Stands in for the camera in the demo. It sees the demo lights where they really are, as a tree twice as tall as
/// their layouts, from in front of it for the first scan and a little further around one side or the other for each
/// scan after. Each LED shows the color of the last frame its light was sent, except those on the far side of the tree.
public struct DemoCamera: MappingCamera {
    static let (width, height, focalLength) = (360, 640, 0.75)
    /// How far around from the front, in degrees, each scan is taken from, before they start over.
    static let turns = [0.0, 35, -35, 70, -70, 105, -105, 140, -140, 180]
    let frames: DemoFrames
    let hosts: [String]
    /// The camera waits for its lights' next frames itself. This only paces it like the phone's camera, so a scan
    /// takes about as long as a real one.
    public let settle = Duration.milliseconds(150)
    public let fieldOfView = 2 * atan(0.5 / focalLength) * 180 / .pi

    public func photo(scan: Int) async throws -> Photo {
        for (host, sent) in zip(hosts, hosts.map(frames.packets)) {
            let fragments = (DemoLights.places[host, default: []].count * 3 - 1) / Realtime.fragmentSize + 1
            while frames.packets(to: host) < sent + 2 * fragments {
                try await Task.sleep(for: .milliseconds(5))
            }
        }
        return Self.photo(of: Dictionary(uniqueKeysWithValues: hosts.map { ($0, frames.frame(of: $0)) }), scan: scan)
    }

    /// Where the camera stands for `scan`, 3.4 m from the trunk and aimed at the middle of the tree.
    static func pose(scan: Int) -> Pose {
        let angle = turns[scan % turns.count] * .pi / 180
        let center = SIMD3(3.4 * sin(angle), 1.1, 3.4 * cos(angle))
        let forward = normalize(SIMD3(0, 0.95, 0) - center)
        let right = normalize(cross(forward, SIMD3(0, 1, 0)))
        let rotation = simd_double3x3(rows: [right, cross(forward, right), forward])
        return Pose(rotation: rotation, translation: -(rotation * center))
    }

    /// What the camera sees for `scan` while each light shows its frame in `frames`.
    static func photo(of frames: [String: [UInt8]], scan: Int) -> Photo {
        var pixels = [UInt8](repeating: 8, count: width * height * 3)
        let pose = pose(scan: scan)
        for (host, frame) in frames {
            for (led, place) in DemoLights.places[host, default: []].enumerated() where led * 3 + 2 < frame.count {
                guard let at = spot(of: place, from: pose) else { continue }
                let color = frame[led * 3..<led * 3 + 3].map { UInt8(8 + min(247, Int($0) * 7 / 4)) }
                let (x, y) = (Int(at.x * Double(height)), Int(at.y * Double(height)))
                for py in max(y - 1, 0)...min(y + 1, height - 1) {
                    for px in max(x - 1, 0)...min(x + 1, width - 1) {
                        for channel in 0..<3 {
                            let i = (py * width + px) * 3 + channel
                            pixels[i] = max(pixels[i], color[channel])
                        }
                    }
                }
            }
        }
        return Photo(width: width, height: height, pixels: pixels, down: pose.rotation * SIMD3(0, -1, 0))
    }

    /// Where `place` shows up in a photo taken from `pose`, or nil where it's out of the picture or the rest of the
    /// tree hides it.
    static func spot(of place: Layout.Point, from pose: Pose) -> Spot? {
        let point = SIMD3(place.x, 2 * place.y, place.z)
        let outward = SIMD3(place.x, 0, place.z)
        guard length(outward) < 0.05 || dot(normalize(outward), normalize(pose.center - point)) > -0.3,
            pose.depth(of: point) > 0
        else { return nil }
        let ray = pose.ray(to: point)
        let spot = Spot(x: Double(width) / 2 / Double(height) + focalLength * ray.x, y: 0.5 + focalLength * ray.y)
        guard (0..<Double(width) / Double(height)).contains(spot.x), (0..<1).contains(spot.y) else { return nil }
        return spot
    }
}

extension AppModel {
    /// The demo's stand-in for the camera, pointed at `target`'s lights, or nil outside the demo.
    public func demoCamera(for target: Target) -> DemoCamera? {
        demoFrames.map { DemoCamera(frames: $0, hosts: members(of: target).map(\.host)) }
    }
}
