import SwiftUI
import TinselKit

/// Turns on Live, which plays the pattern on the lights as it changes, without storing it.
struct LiveToggle: View {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio
    let target: Target

    var body: some View {
        @Bindable var studio = studio
        let isPlaying = model.liveTarget == target
        Section {
            Toggle(isOn: $studio.isLive) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(isPlaying ? Color.stateError : Color.textMuted)
                        .frame(width: 10, height: 10)
                        .frame(width: 30, height: 30)
                        .background((isPlaying ? Color.stateError : Color.textMuted).opacity(0.18), in: .rect(cornerRadius: 8))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Live")
                        Text(isPlaying ? "Playing on \(model.name(of: target))" : "Plays on \(model.name(of: target)) as you edit")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
            }
        } footer: {
            Text("Live shows the pattern on the lights without storing it, and stops when you leave the Studio.")
        }
    }
}

/// Keeps the lights showing what the Studio draws while Live is on, and puts them back once it's off.
struct LivePlayback: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio
    @Environment(\.scenePhase) private var scenePhase
    let target: Target

    func body(content: Content) -> some View {
        let request = LiveRequest(
            isLive: studio.isLive, target: target, effectID: studio.effectID, options: studio.options,
            brightness: studio.brightness, seconds: studio.seconds, fps: studio.fps)
        content
            .task(id: request) { await follow(request) }
            .onChange(of: scenePhase) { if scenePhase != .active { stop() } }
            .onDisappear { stop() }
    }

    private func follow(_ request: LiveRequest) async {
        guard request.isLive else { return stop() }
        do {
            try await Task.sleep(for: .milliseconds(300))
            try await model.showLive(studio, on: target)
        } catch is CancellationError {
        } catch is EffectError {
        } catch {
            model.problem = error.localizedDescription
            stop()
        }
    }

    private func stop() {
        studio.isLive = false
        Task {
            do { try await model.stopLive() } catch { model.problem = error.localizedDescription }
        }
    }
}

private struct LiveRequest: Equatable {
    var isLive: Bool
    var target: Target
    var effectID: String
    var options: EffectOptions
    var brightness: Double
    var seconds: Int
    var fps: Int
}
