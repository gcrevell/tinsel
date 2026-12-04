import SwiftUI
import TinselKit

/// Plays one of the effects built into the lights, ringing the one that's playing.
struct EffectsRow: View {
    @Environment(AppModel.self) private var model
    let target: Target
    @State private var couldntRead = false

    var body: some View {
        let state = model.state(of: target)
        Group {
            if let count = model.effectCount(of: target) {
                tiles(count: count, playing: model.choosing[target].map(\.effectID) ?? state.effectID)
                    .disabled(!state.canTurnOnOrOff)
                    .opacity(state.canTurnOnOrOff ? 1 : 0.4)
            } else if couldntRead {
                Text("Tinsel couldn't read which effects these lights have.").foregroundStyle(Color.textMuted)
            } else if case .offline = state {
                Text("Tinsel lists the effects once it can reach the lights.").foregroundStyle(Color.textMuted)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .task(id: state) {
            guard state.canTurnOnOrOff else { return }
            let loaded = await model.loadEffectCounts(target)
            if !Task.isCancelled { couldntRead = !loaded }
        }
    }

    private func tiles(count: Int, playing: Int?) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(0..<count, id: \.self) { id in
                let isPlaying = id == playing
                Button { model.choose(.effect(id), for: target) } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "sparkles").font(.system(size: 17, weight: .semibold))
                        Text("Effect \(id + 1)").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(isPlaying ? Color.accentPrimary : Color.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(isPlaying ? Color.accentPrimary.opacity(0.1) : Color.surfaceRaised, in: .rect(cornerRadius: 10))
                    .overlay {
                        if isPlaying { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentPrimary, lineWidth: 1.5) }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Effect \(id + 1)")
                .accessibilityAddTraits(isPlaying ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}
