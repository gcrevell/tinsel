import SwiftUI
import TinselKit

/// Lights each LED of `target` in turn and finds it with `camera`, one side of the tree at a time.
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

    var body: some View {
        ZStack {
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
        .task(id: attempt) { await captureSide() }
    }

    private var sidePill: some View {
        VStack(spacing: 6) {
            Text("Side \(min(views.count + 1, sides.count)) of \(sides.count)").font(.headline)
            HStack(spacing: 6) {
                ForEach(sides.indices, id: \.self) { i in
                    Capsule()
                        .fill(i == views.count ? Color.accentPrimary : Color.white.opacity(i < views.count ? 0.7 : 0.25))
                        .frame(width: i == views.count ? 22 : 8, height: 6)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }

    private var panel: some View {
        let total = model.members(of: target).reduce(0) { $0 + $1.ledCount }
        let shown = current ?? views.last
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
            if let failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.stateWarning)
                Button("Try Again", systemImage: "arrow.clockwise") { attempt += 1 }
                    .buttonStyle(PrimaryButtonStyle())
            } else if current == nil && views.count < sides.count {
                Text("Side \(views.count) done. Walk a quarter of the way around the tree to the right.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                Button("Start Side \(views.count + 1)", systemImage: "camera.fill") { attempt += 1 }
                    .buttonStyle(PrimaryButtonStyle())
            } else if current == nil {
                Button("Done", action: close)
                    .buttonStyle(PrimaryButtonStyle())
            }
            if views.count < sides.count {
                Button(role: .cancel, action: close) {
                    Text("Cancel").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                .foregroundStyle(Color.stateError)
                .fontWeight(.semibold)
            }
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .frame(maxWidth: 540)
    }

    private func captureSide() async {
        guard views.count < sides.count else { return }
        let side = sides[views.count]
        (failure, current) = (nil, MappingView(side: side, center: 0.5, spots: []))
        do {
            views.append(try await model.capture(target, from: side, with: camera) { current = $0 })
        } catch {
            failure = error.localizedDescription
        }
        current = nil
    }
}
