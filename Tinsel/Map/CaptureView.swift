import AVFoundation
import SwiftUI
import TinselKit

/// Flashes every LED of `target` at once and finds each one with `camera`, one scan from wherever the phone is at a
/// time, for as many scans as it takes, then shows the layout worked out from them to review.
struct CaptureView: View {
    @Environment(AppModel.self) private var model
    let target: Target
    let camera: any MappingCamera
    let close: () -> Void
    @State private var views: [MappingView] = []
    /// How many photos the scan under way has taken, of how many.
    @State private var scanning: (taken: Int, of: Int)?
    @State private var failure: String?
    @State private var attempt = 0
    @State private var finishing = false
    @State private var review: MappedLayout?
    @State private var retaking: Int?
    /// The scan just taken, until the review opens.
    @State private var lastScan: Int?
    @State private var cameraOpen = false
    @State private var preview: AVCaptureSession?

    var body: some View {
        ZStack {
            if let layout = review {
                MapReview(
                    target: target, views: views, layout: layout, close: close,
                    retake: { index in
                        retaking = index
                        leaveReview()
                    },
                    addScan: leaveReview,
                    remove: remove)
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
            FoundSpots(view: scanning == nil && retaking == nil ? lastScan.map { views[$0] } : nil)
                .ignoresSafeArea()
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
                    Text("Scan \(next + 1)")
                        .font(.headline)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .glassEffect(.regular, in: .capsule)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                Label(
                    scanning == nil ? "Fit the whole tree in the picture" : "Hold still while the lights flash",
                    systemImage: scanning == nil ? "viewfinder" : "hand.raised.fill"
                )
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
        .task(id: attempt) { if cameraOpen { await captureScan() } else { await openCamera() } }
        .task(id: finishing) { if finishing { await finish() } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            (camera as? PhoneCamera)?.stop()
        }
    }

    private var panel: some View {
        let total = model.members(of: target).reduce(0) { $0 + $1.ledCount }
        let found = foundSoFar
        let (title, done, of) = if let scanning {
            (scanning.taken < scanning.of ? "Photo \(scanning.taken + 1) of \(scanning.of)" : "Finding the LEDs…", scanning.taken, scanning.of)
        } else {
            ("\(found) of \(total) LEDs found", found, total)
        }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title3.weight(.semibold).monospacedDigit())
                Spacer()
                Text("\(done * 100 / max(of, 1))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.textSecondary)
            }
            ProgressView(value: Double(done), total: Double(max(of, 1)))
                .tint(Color.accentPrimary)
            if let failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.stateWarning)
            }
            if scanning == nil {
                Text(hint(unfound: total - found))
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                Button("Start Scan \(next + 1)", systemImage: "camera.fill") { attempt += 1 }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!cameraOpen && failure == nil)
            }
            HStack(spacing: 12) {
                if scanning == nil, !views.isEmpty {
                    Button { finishing = true } label: {
                        Text("Done").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                    .disabled(finishing)
                }
                Button(role: .cancel, action: close) {
                    Text("Cancel").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                .foregroundStyle(Color.stateError)
            }
            .fontWeight(.semibold)
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .frame(maxWidth: 540)
    }

    private func hint(unfound: Int) -> String {
        if let retaking {
            return views.count == 1
                ? "To replace scan \(retaking + 1), scan again from anywhere you can see the tree."
                : "To replace scan \(retaking + 1), scan again from within a few steps of another scan, so both see many of the same LEDs."
        }
        if views.isEmpty { return "Stand just far enough back for the whole tree to fit, and hold the phone still while the lights flash." }
        let lit = switch unfound {
        case 0: "Every LED has been found."
        case 1: "1 LED hasn't been found yet. It's lit red on the tree."
        default: "\(unfound) LEDs haven't been found yet. They're lit red on the tree."
        }
        let then = views.count == 1
            ? "Take a few steps to one side and scan again, so Tinsel can tell how far back each LED is. Or tap Done for a flat map."
            : unfound == 0 ? "Tap Done, or scan again from somewhere new to make the map more exact."
            : "Scan again from where you can see them, or tap Done."
        return [lastScan.map { "Scan \($0 + 1) done." }, lit, then].compactMap(\.self).joined(separator: " ")
    }

    /// The LEDs some scan found, leaving out strays as the layout does.
    private var foundSoFar: Int {
        Mapping.clearestScans(of: views, wires: model.members(of: target).map(\.ledCount)).count { $0 != nil }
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

    /// The scan to take next: the one being retaken, or a new one.
    private var next: Int { retaking ?? views.count }

    private func captureScan() async {
        let index = next
        let leds = model.members(of: target).reduce(0) { $0 + $1.ledCount }
        (failure, scanning) = (nil, (0, FlashCode(ledCount: leds).photoCount))
        (camera as? PhoneCamera)?.newScan()
        do {
            let view = try await model.capture(target, scan: index, with: camera) { taken, of in scanning = (taken, of) }
            if retaking == nil {
                views.append(view)
            } else {
                views[index] = view
            }
            (retaking, lastScan) = (nil, index)
        } catch {
            failure = error.localizedDescription
        }
        scanning = nil
        try? await model.showUnmapped(target, after: views)
    }

    private func leaveReview() {
        (review, cameraOpen, preview, lastScan) = (nil, false, nil, nil)
    }

    private func remove(_ index: Int) async throws {
        var kept = views
        kept.remove(at: index)
        let layout = try await model.layout(from: kept, for: target)
        try Task.checkCancellation()
        (views, review) = (kept, layout)
        try? await model.showUnmapped(target, after: views)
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

/// Each LED a scan found, where the camera saw it.
struct FoundSpots: View {
    let view: MappingView?

    var body: some View {
        Canvas { context, size in
            guard let view else { return }
            let scale = min(size.width / (2 * view.center), size.height)
            let origin = CGPoint(x: size.width / 2 - view.center * scale, y: (size.height - scale) / 2)
            for spot in view.spots.compactMap(\.self) {
                let at = CGPoint(x: origin.x + spot.x * scale, y: origin.y + spot.y * scale)
                context.stroke(
                    Path(ellipseIn: CGRect(x: at.x - 3.5, y: at.y - 3.5, width: 7, height: 7)),
                    with: .color(Color.stateSuccess.opacity(0.75)), lineWidth: 1.2)
            }
        }
        .accessibilityHidden(true)
    }
}
