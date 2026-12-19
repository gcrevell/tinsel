import SwiftUI
import TinselKit

/// The movie's name, length, frame rate and brightness, and how much of the lights' free space it takes.
struct MovieSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio
    let target: Target

    var body: some View {
        @Bindable var studio = studio
        Section {
            LabeledContent("Name") {
                HStack(spacing: 8) {
                    TextField("Name", text: Binding { studio.movieName } set: { studio.movieName = String($0.prefix(maxMovieNameLength)) })
                        .multilineTextAlignment(.trailing)
                        .autocorrectionDisabled()
                    Text("\(studio.movieName.count)/\(maxMovieNameLength)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Color.textMuted)
                        .accessibilityHidden(true)
                }
            }
            Stepper(value: $studio.seconds, in: 1...60) {
                LabeledContent("Length", value: "\(studio.seconds) s")
            }
            Stepper(value: $studio.fps, in: 4...24) {
                LabeledContent("Frame rate", value: "\(studio.fps) fps")
            }
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("Brightness", value: percent(studio.brightness))
                    .accessibilityHidden(true)
                Slider(value: Binding { studio.brightness } set: { studio.brightness = ($0 * 20).rounded() / 20 }, in: 0.05...1) {
                    Text("Brightness")
                }
                .accessibilityValue(Text(percent(studio.brightness)))
            }
            .padding(.vertical, 4)
        } header: {
            Text("Movie")
        } footer: {
            Text(budget)
        }
        .task(id: target) { _ = await model.loadMovies(target) }
    }

    /// How much room the movie takes on the light with the least free.
    private var budget: String {
        let frames = "\(studio.frameCount) frames"
        guard let storage = model.movieStorage(of: target) else { return "\(frames) on each light." }
        let fullest = if case .group = target { "the fullest light" } else { model.name(of: target) }
        if storage.movies.count >= storage.maxMovies {
            return "\(frames), but \(fullest) already holds \(storage.maxMovies) movies, as many as it can."
        }
        guard studio.frameCount <= storage.usableFrames else {
            return "\(frames), more than the \(storage.usableFrames) free on \(fullest). Make it shorter or lower its frame rate."
        }
        let share = max(0.01, Double(studio.frameCount) / Double(storage.usableFrames))
        return "\(frames), \(percent(share)) of the free space on \(fullest)."
    }

    private func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}
