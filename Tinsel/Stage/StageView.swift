import SwiftUI
import TinselKit

struct StageCamera: Equatable {
    var yaw = -0.62
    var pitch = 0.3
}

/// Draws a light's space, x and z from -1 to 1 and y from 0 to 1, in perspective.
struct Projection {
    let size: CGSize
    let camera: StageCamera
    var radius = 1.75

    func callAsFunction(_ x: Double, _ y: Double, _ z: Double) -> (point: CGPoint, depth: Double, scale: Double) {
        let distance = 3.5 * radius
        let side = min(size.width, size.height)
        let half = side / 2 - min(12, side * 0.03)
        let focal = half * sqrt(distance * distance - radius * radius) / radius
        let (cy, sy, cp, sp) = (cos(camera.yaw), sin(camera.yaw), cos(camera.pitch), sin(camera.pitch))
        let height = (y - 0.5) * 2
        let x1 = x * cy + z * sy
        let z1 = -x * sy + z * cy
        let y2 = height * cp - z1 * sp
        let depth = height * sp + z1 * cp
        let scale = focal / (distance - depth)
        return (CGPoint(x: size.width / 2 + x1 * scale, y: size.height / 2 - y2 * scale), depth, scale * distance / focal)
    }
}

/// Every LED as a glowing dot. `colors` holds red, green and blue for each point in turn.
struct PointCloud: View {
    let points: [LEDPoint]
    let colors: [UInt8]
    var camera = StageCamera()
    var showsGrid = true
    /// How far from the middle the view reaches, so a smaller radius draws the LEDs bigger.
    var radius = 1.75
    var dotScale: Double?

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.stage))
            let project = Projection(size: size, camera: camera, radius: radius)
            let k = dotScale ?? max(0.5, min(1.15, min(size.width, size.height) / 480))
            if showsGrid {
                var grid = Path()
                for v in stride(from: -1.0, through: 1.0, by: 0.5) {
                    grid.move(to: project(v, 0, -1).point)
                    grid.addLine(to: project(v, 0, 1).point)
                    grid.move(to: project(-1, 0, v).point)
                    grid.addLine(to: project(1, 0, v).point)
                }
                context.stroke(grid, with: .color(.white.opacity(0.07)), lineWidth: 1)
            }
            let projected = points.indices.map { i in
                let p = points[i]
                let rgb = colors.count >= i * 3 + 3 ? (colors[i * 3], colors[i * 3 + 1], colors[i * 3 + 2]) : (0, 0, 0)
                return (place: project(p.x, p.y, p.z), rgb: rgb)
            }.sorted { $0.place.depth < $1.place.depth }

            var bulbs = Path()
            for q in projected {
                bulbs.addEllipse(in: circle(q.place.point, 1.6 * q.place.scale * k))
            }
            context.fill(bulbs, with: .color(.white.opacity(0.1)))

            let lit = projected.filter { Int($0.rgb.0) + Int($0.rgb.1) + Int($0.rgb.2) >= 6 }
            context.blendMode = .plusLighter
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: 4.5 * k))
                for q in lit {
                    glow.fill(Path(ellipseIn: circle(q.place.point, 5.5 * q.place.scale * k)), with: .color(color(q.rgb).opacity(0.42)))
                }
            }
            for q in lit {
                context.fill(Path(ellipseIn: circle(q.place.point, 2.2 * q.place.scale * k)), with: .color(color(q.rgb, lift: 40)))
            }
        }
    }

    private func circle(_ center: CGPoint, _ radius: Double) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private func color(_ rgb: (UInt8, UInt8, UInt8), lift: Double = 0) -> Color {
        Color(
            red: min(255, Double(rgb.0) + lift) / 255, green: min(255, Double(rgb.1) + lift) / 255,
            blue: min(255, Double(rgb.2) + lift) / 255)
    }
}

/// A point cloud you turn by dragging sideways, and reset with a double tap. While `spins` is on it turns
/// slowly on its own, as of `date`.
struct InteractiveStage: View {
    let points: [LEDPoint]
    let colors: [UInt8]
    var spins = false
    var date = Date.now

    @State private var camera = StageCamera()
    @State private var spinStart: Date?
    private static let spinSpeed = 0.35

    var body: some View {
        PointCloud(points: points, colors: colors, camera: shownCamera)
            .contentShape(.rect)
            .gesture(SidewaysPan { step in
                camera.yaw += step.width * 0.01
                camera.pitch = min(1.35, max(-1.35, camera.pitch + step.height * 0.008))
            })
            .onTapGesture(count: 2) {
                camera = StageCamera()
                if spins { spinStart = .now }
            }
            .onChange(of: spins, initial: true) {
                if spins {
                    spinStart = .now
                } else if let spinStart {
                    camera.yaw += Date.now.timeIntervalSince(spinStart) * Self.spinSpeed
                    self.spinStart = nil
                }
            }
            .accessibilityLabel("3D preview of every LED. Drag sideways to turn it.")
    }

    private var shownCamera: StageCamera {
        var shown = camera
        if spins, let spinStart { shown.yaw += date.timeIntervalSince(spinStart) * Self.spinSpeed }
        return shown
    }
}

/// A drag that has to start sideways, so one that starts up or down scrolls the page instead.
/// Once it has started, it reports movement in any direction.
struct SidewaysPan: UIGestureRecognizerRepresentable {
    let moved: (CGSize) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let step = pan.translation(in: pan.view)
        pan.setTranslation(.zero, in: pan.view)
        moved(CGSize(width: step.x, height: step.y))
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}
