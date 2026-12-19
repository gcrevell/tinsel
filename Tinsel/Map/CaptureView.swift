import AVFoundation
import SwiftUI
import TinselKit

/// Lights each LED of `target` in turn and finds it with `camera`, one side of the tree at a time, then shows the
/// layout worked out from them to review.
struct CaptureView: View {
    @Environment(AppModel.self) private var model
    let target: Target
    let sides: [Side]
    let camera: any MappingCamera
    let close: () -> Void
    @State private var views: [MappingView] = []
    @State private var current: MappingView?
    @State private var failure: String?
    @State private var attempt = 0
    @State private var started = Date.now
    @State private var pausedAt: Date?
    @State private var finishing = false
    @State private var review: MappedLayout?
    @State private var retaking: Int?
    @State private var cameraOpen = false
    @State private var preview: AVCaptureSession?

    var body: some View {
        ZStack {
            if let layout = review {
                MapReview(target: target, views: views, layout: layout, close: close) { side in
                    if side == nil { views = [] }
                    (review, retaking, cameraOpen, preview) = (nil, side, false, nil)
                }
            } else {
                capture
            }
        }
        .onDisappear { Task { try? await model.endMapping() } }
    }

    private var capture: some View {
        ZStack {
            if let preview {
                CameraPreview(session: preview).ignoresSafeArea()
            }
            FoundSpots(view: shown, newest: current.flatMap { $0.spots.isEmpty ? nil : "LED \(place(of: $0.spots.count - 1).number)" })
                .ignoresSafeArea()
            GuideLine().ignoresSafeArea()
            VStack(spacing: 12) {
                HStack {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Close")
                    Spacer()
                    sidePill
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                Label("Keep the tree's center on the line", systemImage: "arrow.left.and.right")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: .capsule)
                Spacer()
                panel
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .background(Color.stage)
        .foregroundStyle(Color.textPrimary)
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .task(id: attempt) { if cameraOpen { await captureSide() } else { await openCamera() } }
        .task(id: finishing) { if finishing { await finish() } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            (camera as? PhoneCamera)?.stop()
        }
    }

    private var sidePill: some View {
        VStack(spacing: 6) {
            Text("Side \((next ?? sides.count - 1) + 1) of \(sides.count)").font(.headline)
            HStack(spacing: 6) {
                ForEach(sides.indices, id: \.self) { i in
                    Capsule()
                        .fill(i == next ? Color.accentPrimary : Color.white.opacity(i < views.count ? 0.7 : 0.25))
                        .frame(width: i == next ? 22 : 8, height: 6)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }

    private var panel: some View {
        let total = model.members(of: target).reduce(0) { $0 + $1.ledCount }
        let done = shown?.spots.count ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(shown?.spots.count(where: { $0 != nil }) ?? 0) of \(total) LEDs found")
                    .font(.title3.weight(.semibold).monospacedDigit())
                Spacer()
                Text("\(done * 100 / max(total, 1))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.textSecondary)
            }
            ProgressView(value: Double(done), total: Double(max(total, 1)))
                .tint(Color.accentPrimary)
            if let current, failure == nil {
                status(lighting: pausedAt == nil ? current.spots.count : max(current.spots.count - 1, 0), of: total)
            }
            if let failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.stateWarning)
                Button("Try Again", systemImage: "arrow.clockwise") {
                    if next != nil { attempt += 1 } else { finishing = true }
                }
                .buttonStyle(PrimaryButtonStyle())
            } else if current == nil, let next {
                Text(retaking != nil ? "Go back to where you stood for side \(next + 1)."
                    : views.isEmpty ? "Stand back so the whole tree is in the picture."
                    : "Side \(views.count) done. The LEDs no side has found are lit red. Walk a quarter of the way around the tree to the right.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                Button("Start Side \(next + 1)", systemImage: "camera.fill") { attempt += 1 }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!cameraOpen)
            } else if current == nil {
                Button("Done") { finishing = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(finishing)
            }
            if next != nil {
                HStack(spacing: 12) {
                    if current != nil, failure == nil {
                        Button(action: togglePause) {
                            Label(pausedAt != nil ? "Resume" : "Pause", systemImage: pausedAt != nil ? "play.fill" : "pause.fill")
                                .frame(maxWidth: .infinity, minHeight: 34)
                        }
                        .buttonStyle(.glass)
                    }
                    Button(role: .cancel, action: close) {
                        Text("Cancel").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.stateError)
                }
                .fontWeight(.semibold)
            }
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .frame(maxWidth: 540)
    }

    /// The number of an LED of the side on its own light, and that light's name.
    private func place(of led: Int) -> (number: Int, light: String) {
        var start = 0
        for light in model.members(of: target) {
            if led < start + light.ledCount { return (led - start + 1, light.name) }
            start += light.ledCount
        }
        return (led + 1, "")
    }

    private func status(lighting led: Int, of total: Int) -> some View {
        let (number, light) = place(of: led)
        var text = "\(pausedAt == nil ? "Lighting" : "Paused at") LED \(number) on \(light)"
        if led > 0, pausedAt == nil {
            let left = Duration.seconds(Date.now.timeIntervalSince(started) / Double(led) * Double(total - led))
            text += " · about \(left.formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated, maximumUnitCount: 1))) left on this side"
        }
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle().fill(pausedAt == nil ? Color.stateSuccess : Color.stateWarning).frame(width: 7, height: 7)
            Text(text).font(.footnote).foregroundStyle(Color.textSecondary)
        }
    }

    private func openCamera() async {
        failure = nil
        do {
            if let phone = camera as? PhoneCamera {
                try await phone.start()
                preview = phone.session
            }
            cameraOpen = true
        } catch {
            failure = error.localizedDescription
        }
        try? await model.showUnmapped(target, after: views)
    }

    /// The side to map next: the one being retaken, or the first not mapped yet.
    private var next: Int? { retaking ?? (views.count < sides.count ? views.count : nil) }

    private var shown: MappingView? { current ?? (retaking == nil ? views.last : nil) }

    private func captureSide() async {
        guard let next else { return }
        (failure, current, started, pausedAt) = (nil, MappingView(side: sides[next], center: 0.5, spots: []), .now, nil)
        do {
            let view = try await model.capture(target, from: sides[next], with: camera) { view in
                current = view
                while pausedAt != nil, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            }
            if retaking == nil { views.append(view) } else { views[next] = view }
            retaking = nil
        } catch {
            failure = error.localizedDescription
        }
        current = nil
        try? await model.showUnmapped(target, after: views)
    }

    /// Holds the LED that's lit until resumed, and leaves the paused time out of the estimate of what's left.
    private func togglePause() {
        if let pausedAt {
            started += Date.now.timeIntervalSince(pausedAt)
            self.pausedAt = nil
        } else {
            pausedAt = .now
        }
    }

    private func finish() async {
        failure = nil
        do {
            review = try await model.layout(from: views, for: target)
        } catch {
            failure = error.localizedDescription
        }
        finishing = false
    }
}

/// Each LED found so far where the camera saw it, with `newest` marking the last one if it was found.
struct FoundSpots: View {
    let view: MappingView?
    let newest: String?

    var body: some View {
        Canvas { context, size in
            guard let view else { return }
            let scale = min(size.width / (2 * view.center), size.height)
            let origin = CGPoint(x: size.width / 2 - view.center * scale, y: (size.height - scale) / 2)
            func point(_ spot: Spot) -> CGPoint { CGPoint(x: origin.x + spot.x * scale, y: origin.y + spot.y * scale) }
            for spot in view.spots.compactMap(\.self) {
                let at = point(spot)
                context.stroke(Path(ellipseIn: CGRect(x: at.x - 3.5, y: at.y - 3.5, width: 7, height: 7)),
                               with: .color(Color.stateSuccess.opacity(0.75)), lineWidth: 1.2)
            }
            guard let newest, let spot = view.spots.last.flatMap(\.self) else { return }
            let at = point(spot)
            var corners = Path()
            for (dx, dy) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] {
                let corner = CGPoint(x: at.x + dx * 22, y: at.y + dy * 22)
                corners.move(to: CGPoint(x: corner.x - dx * 10, y: corner.y))
                corners.addLine(to: corner)
                corners.addLine(to: CGPoint(x: corner.x, y: corner.y - dy * 10))
            }
            context.stroke(corners, with: .color(Color.synAmber), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            context.draw(Text(newest).font(.caption2.weight(.bold)).foregroundStyle(Color.synAmber), at: CGPoint(x: at.x, y: at.y - 32))
        }
        .accessibilityHidden(true)
    }
}

/// Where to keep the tree's center, down the middle of the camera.
struct GuideLine: View {
    var body: some View {
        GeometryReader { geometry in
            let line = Path { path in
                path.move(to: CGPoint(x: geometry.size.width / 2, y: 0))
                path.addLine(to: CGPoint(x: geometry.size.width / 2, y: geometry.size.height))
            }
            line.stroke(Color.white.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [10, 7]))
                .shadow(color: .black.opacity(0.6), radius: 2)
            line.stroke(Color.accentPrimary.opacity(0.35), lineWidth: 8)
                .blur(radius: 6)
        }
        .allowsHitTesting(false)
    }
}
