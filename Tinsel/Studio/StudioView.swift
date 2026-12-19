import SwiftUI
import TinselKit

/// Designs a pattern on the 3D shape of a light or group, previewed on the stage as it's made.
struct StudioView: View {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio

    var body: some View {
        Group {
            if let target {
                GeometryReader { space in
                    let isWide = space.size.width > 700 && space.size.width > space.size.height
                    let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                    layout {
                        StudioStage(target: target)
                            .frame(height: isWide ? nil : space.size.height * 0.45)
                            .padding(16)
                        List {
                            Section("Effect") { EffectGrid() }.panelRow()
                            Section("\(studio.effect.name) Settings") { EffectSettings() }.panelRow()
                            MovieSettings(target: target).panelRow()
                            LiveToggle(target: target).panelRow()
                            UploadButton(target: target)
                        }
                        .themedListBackground()
                        .frame(width: isWide ? 380 : nil)
                    }
                }
                .toolbar { ToolbarItem(placement: .primaryAction) { TargetMenu(target: target) } }
                .task(id: target) { await model.loadLayouts(target) }
                .modifier(LivePlayback(target: target))
            } else {
                ContentUnavailableView(
                    "No Lights Yet", systemImage: "wand.and.sparkles",
                    description: Text("Add a light on the Lights tab to design a pattern for it."))
            }
        }
        .background(Color.surfacePage)
        .navigationTitle("Studio")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The chosen light or group, or the first group, or the first light.
    private var target: Target? {
        if let chosen = studio.target, !model.members(of: chosen).isEmpty { return chosen }
        return model.library.groups.first.map { .group($0.id) } ?? model.library.lights.first.map { .light($0.id) }
    }
}

struct StudioStage: View {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio
    let target: Target
    @State private var spins = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !studio.isPlaying && !spins)) { context in
            let frame = studio.frame(at: context.date)
            VStack(spacing: 10) {
                ZStack {
                    Color.stage
                    if let points = model.points(for: target) {
                        switch studio.renderer(for: points) {
                        case .success(let renderer):
                            InteractiveStage(
                                points: points, colors: (try? renderer.frame(at: Double(frame) / Double(studio.frameCount))) ?? [],
                                spins: spins, date: context.date)
                        case .failure(let error):
                            Label(error.message, systemImage: "exclamationmark.triangle.fill")
                                .font(.callout.monospaced())
                                .foregroundStyle(.white)
                                .symbolRenderingMode(.multicolor)
                                .padding()
                        }
                    } else {
                        ProgressView().tint(.white)
                    }
                }
                .clipShape(.rect(cornerRadius: 22))
                Transport(frame: frame, spins: $spins)
            }
        }
    }
}

/// Plays or pauses the stage, moves it to any frame of the movie, and spins it.
struct Transport: View {
    @Environment(Studio.self) private var studio
    let frame: Int
    @Binding var spins: Bool

    var body: some View {
        let time = (Double(frame) / Double(studio.fps)).formatted(.number.precision(.fractionLength(1))) + " s"
        HStack(spacing: 12) {
            Button { studio.togglePlaying() } label: {
                Image(systemName: studio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .accessibilityLabel(studio.isPlaying ? "Pause" : "Play")
            Slider(
                value: Binding { Double(frame) } set: { studio.scrub(to: Int($0.rounded())) },
                in: 0...Double(max(1, studio.frameCount - 1))
            ) {
                Text("Playhead")
            }
            .accessibilityValue(time)
            Text(time)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Color.textSecondary)
                .frame(minWidth: 44, alignment: .trailing)
                .accessibilityHidden(true)
            Toggle("Spin", isOn: $spins)
                .toggleStyle(.button)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .fontWeight(.semibold)
        }
        .padding(.horizontal, 4)
    }
}

struct TargetMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio
    let target: Target

    var body: some View {
        Menu {
            Picker("Play On", selection: Binding(get: { target }, set: { studio.target = $0 })) {
                ForEach(model.library.groups) { Text($0.name).tag(Target.group($0.id)) }
                ForEach(model.library.lights) { Text($0.name).tag(Target.light($0.id)) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(model.name(of: target))
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .fontWeight(.semibold)
        }
        .accessibilityLabel("Play On")
        .accessibilityValue(model.name(of: target))
    }
}

struct EffectGrid: View {
    @Environment(Studio.self) private var studio

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(Effects.all) { effect in
                let isChosen = effect.id == studio.effectID
                Button { studio.effectID = effect.id } label: {
                    VStack(spacing: 6) {
                        EffectSwatch(colors: EffectSwatch.colors[effect.id] ?? [])
                            .frame(height: 24)
                            .clipShape(.rect(cornerRadius: 5))
                        Text(effect.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isChosen ? Color.accentPrimary : Color.textPrimary)
                    }
                    .padding(6)
                    .background(isChosen ? Color.accentPrimary.opacity(0.1) : Color.surfaceRaised, in: .rect(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(isChosen ? Color.accentPrimary : Color.borderDefault, lineWidth: isChosen ? 1.5 : 1)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(effect.name)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}

/// Each effect's first frame with its default options, on a cylinder unrolled into 18 columns of 5 LEDs.
struct EffectSwatch: View {
    static let columns = 18, rows = 5
    static let colors = Dictionary(uniqueKeysWithValues: Effects.all.map { effect in
        let points = (0..<columns * rows).map { i in
            let angle = Double(i / rows) / Double(columns) * 2 * .pi
            return LEDPoint(x: cos(angle) * 0.6, y: 1 - Double(i % rows) / Double(rows - 1), z: sin(angle) * 0.6, index: i)
        }
        return (effect.id, (try? PatternRenderer(effect: effect, options: [:], brightness: 1, points: points).frame(at: 0)) ?? [])
    })
    let colors: [UInt8]

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.stage))
            let dx = size.width / Double(Self.columns), dy = size.height / Double(Self.rows), r = min(dx, dy) * 0.36
            for i in 0..<min(colors.count / 3, Self.columns * Self.rows) {
                let x = dx * (Double(i / Self.rows) + 0.5), y = dy * (Double(i % Self.rows) + 0.5)
                let color = Color(red: Double(colors[i * 3]) / 255, green: Double(colors[i * 3 + 1]) / 255, blue: Double(colors[i * 3 + 2]) / 255)
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
