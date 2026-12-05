import SwiftUI
import TinselKit

/// How many sides to map a light or group from, and how to get a good map.
struct MapSetupSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let target: Target
    @State private var sides = 4
    @State private var capture: Capture?
    @State private var restoring = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SidesDiagram(sides: sides)
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.stage)
                }
                Section {
                    Picker("Sides", selection: $sides.animation(.snappy)) {
                        Text("2 sides").tag(2)
                        Text("4 sides").tag(4)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    Text(sides == 4
                        ? "Walk around the tree and map it from the front, the right, the back and the left. Best for a tree in the middle of a room."
                        : "Map it from the front, then from its right. Enough for a tree against a wall.")
                }
                Section("Before You Start") {
                    tip("lightbulb.min", "Dim the room", "Turn off other lights so the camera only sees one LED at a time.")
                    tip("figure.stand", "Stand back", "About 6 feet away, so the whole tree is in the picture.")
                    tip("iphone.gen3", "Hold steady", "Keep the tree's center on the guide line until the side is done.")
                }
                .panelRow()
                if model.demoCamera(for: target) != nil || PhoneCamera.isAvailable {
                    Section {
                        Button("Open Camera", systemImage: "camera.fill") { openCamera() }
                            .buttonStyle(PrimaryButtonStyle())
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
                if model.hasOldLayout(target) {
                    Section {
                        Button(restoring ? "Restoring…" : "Restore Old Layout", systemImage: "clock.arrow.circlepath") { restoring = true }
                            .disabled(restoring)
                    } footer: {
                        if let failure {
                            Label(failure, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.stateWarning)
                        } else {
                            Text("Puts back the layout from before the last map. Restore again to undo it.")
                        }
                    }
                    .panelRow()
                }
            }
            .task(id: restoring) { if restoring { await restore() } }
            .fullScreenCover(item: $capture) { capture in
                CaptureView(target: target, sides: sides == 4 ? Side.allCases : [.front, .right], camera: capture.camera) { dismiss() }
            }
            .themedListBackground()
            .listSectionSpacing(.compact)
            .navigationTitle("Map \(model.name(of: target))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }

    private func openCamera() {
        let camera: any MappingCamera = if let demo = model.demoCamera(for: target) { demo } else { PhoneCamera() }
        capture = Capture(camera: camera)
    }

    private func restore() async {
        failure = nil
        do {
            try await model.restoreOldLayout(for: target)
            dismiss()
        } catch {
            (failure, restoring) = (error.localizedDescription, false)
        }
    }

    /// The camera a capture view maps with, made once when it opens.
    private struct Capture: Identifiable {
        let id = UUID()
        let camera: any MappingCamera
    }

    private func tip(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(systemImage: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(text).font(.subheadline).foregroundStyle(Color.textSecondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// The tree from above, with a phone at each place to stand: the front at the bottom, then walking to the right.
struct SidesDiagram: View {
    let sides: Int

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                .frame(width: 150, height: 150)
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0x1F4A2E), Color(hex: 0x0E2216)], center: .center, startRadius: 2, endRadius: 34))
                .frame(width: 64, height: 64)
                .overlay {
                    ConiferGlyph()
                        .fill(LinearGradient(colors: [Color(hex: 0x9CFFC9), Color(hex: 0x2FB872)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 30, height: 36)
                }
            ForEach(0..<sides, id: \.self) { i in
                let angle = Double.pi / 2 - Double(i) * .pi / 2
                VStack(spacing: 2) {
                    Image(systemName: "iphone.gen3")
                        .font(.system(size: 22))
                        .rotationEffect(.radians(angle + .pi / 2))
                    Text("\(i + 1)")
                        .font(.caption2.weight(.bold))
                }
                .foregroundStyle(i == 0 ? Color(hex: 0xC896FF) : Color.white.opacity(0.6))
                .offset(x: cos(angle) * 96, y: sin(angle) * 76)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(sides == 4 ? "Stand in front of the tree, then walk around it to the right" : "Stand in front of the tree, then to its right")
    }
}

struct ConiferGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (top, bottom, half) in [(0.0, 0.42, 0.28), (0.2, 0.66, 0.4), (0.4, 0.88, 0.5)] {
            path.move(to: CGPoint(x: rect.midX, y: rect.minY + top * rect.height))
            path.addLine(to: CGPoint(x: rect.midX + half * rect.width, y: rect.minY + bottom * rect.height))
            path.addLine(to: CGPoint(x: rect.midX - half * rect.width, y: rect.minY + bottom * rect.height))
            path.closeSubpath()
        }
        path.addRect(CGRect(x: rect.midX - rect.width * 0.07, y: rect.minY + rect.height * 0.86, width: rect.width * 0.14, height: rect.height * 0.14))
        return path
    }
}
