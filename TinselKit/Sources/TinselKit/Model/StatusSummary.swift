extension TargetState {
    public var isOn: Bool {
        if case .on = self { true } else { false }
    }

    /// Whether every light has answered, so Tinsel knows what to turn on or off.
    public var canTurnOnOrOff: Bool {
        switch self {
        case .on, .off: true
        case .unknown, .offline: false
        }
    }
}

extension RGB {
    public static let warmWhite = RGB(red: 255, green: 201, blue: 138)
}

extension LightStatus {
    /// What the light's showing, in a word or two: the movie's name, or the kind of thing it's playing.
    public var summary: String {
        switch mode.mode {
        case .movie: mode.movieName.flatMap { $0.isEmpty ? nil : $0 } ?? "Movie"
        case .color: color == .warmWhite ? "Warm white" : "Colour"
        case .effect: "Effect"
        case .playlist: "Playlist"
        case .realtime: "Live"
        default: mode.mode.rawValue.capitalized
        }
    }
}
