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
                            .frame(height: isWide ? nil : space.size.height * 0.4)
                            .clipShape(.rect(cornerRadius: 22))
                            .padding(16)
                        List {
                            Section("Effect") { EffectGrid() }.panelRow()
                        }
                        .themedListBackground()
                        .frame(width: isWide ? 380 : nil)
                    }
                }
                .toolbar { ToolbarItem(placement: .primaryAction) { TargetMenu(target: target) } }
                .task(id: target) { await model.loadLayouts(target) }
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

    var body: some View {
        ZStack {
            Color.stage
            if let points = model.points(for: target) {
                if case .success(let renderer) = studio.renderer(for: points) {
                    LiveStage(points: points) { (try? renderer.frame(at: $0)) ?? [] }
                }
            } else {
                ProgressView().tint(.white)
            }
        }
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
                    Text(effect.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isChosen ? Color.accentPrimary : Color.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 44)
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
