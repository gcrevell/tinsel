import SwiftUI
import TinselKit

/// Plays one of the movies stored on the lights, marking the one that's playing, and shows how much room is left.
struct MoviesSection: View {
    @Environment(AppModel.self) private var model
    let target: Target
    @State private var couldntRead = false

    var body: some View {
        let state = model.state(of: target)
        Section {
            if let movies = model.movies(of: target) {
                let playing = model.choosing[target].map(\.movieName) ?? state.movieName
                if movies.isEmpty {
                    Text(isGroup ? "No movie is on all of these lights yet." : "This light has no movies yet.")
                        .foregroundStyle(Color.textMuted)
                }
                ForEach(movies) { movie in
                    let isPlaying = movie.name == playing
                    Button { model.choose(.movie(movie.name), for: target) } label: {
                        MovieRow(movie: movie, isPlaying: isPlaying)
                    }
                    .buttonStyle(.plain)
                    .disabled(!state.canTurnOnOrOff)
                    .opacity(state.canTurnOnOrOff ? 1 : 0.4)
                    .accessibilityLabel(movie.name)
                    .accessibilityAddTraits(isPlaying ? .isSelected : [])
                }
                if let storage = model.movieStorage(of: target) {
                    StorageMeter(storage: storage, isGroup: isGroup)
                }
            } else if couldntRead {
                Text("Tinsel couldn't read which movies these lights have.").foregroundStyle(Color.textMuted)
            } else if case .offline = state {
                Text("Tinsel lists the movies once it can reach the lights.").foregroundStyle(Color.textMuted)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        } header: {
            // On the header, since a task on the section would run once for each row.
            Text("Movies").task(id: state) {
                guard state.canTurnOnOrOff else { return }
                let loaded = await model.loadMovies(target)
                if !Task.isCancelled { couldntRead = !loaded }
            }
        }
        .panelRow()
    }

    private var isGroup: Bool {
        if case .group = target { true } else { false }
    }
}

struct MovieRow: View {
    let movie: Movie
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isPlaying ? "waveform" : "play.fill")
                .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isPlaying ? Color.accentPrimary : Color.textMuted)
                .frame(width: 22)
            Text(movie.name)
                .foregroundStyle(isPlaying ? Color.accentPrimary : Color.textPrimary)
                .fontWeight(isPlaying ? .semibold : .regular)
            Spacer()
            if isPlaying {
                Text("Playing")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentPrimary.opacity(0.1), in: .capsule)
            }
            Text("\(movie.duration, format: .number.precision(.fractionLength(1))) s")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Color.textSecondary)
        }
        .contentShape(.rect)
    }
}

struct StorageMeter: View {
    let storage: MovieStorage
    let isGroup: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Storage", systemImage: "internaldrive")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if isGroup {
                    Text("on the fullest light")
                        .font(.footnote)
                        .foregroundStyle(Color.textMuted)
                }
            }
            ProgressView(value: Double(storage.capacity - storage.availableFrames), total: Double(max(storage.capacity, 1)))
                .tint(.accentPrimary)
            Text("\(storage.movies.count) of \(storage.maxMovies) movies · \(storage.availableFrames.formatted()) of \(storage.capacity.formatted()) frames free")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
