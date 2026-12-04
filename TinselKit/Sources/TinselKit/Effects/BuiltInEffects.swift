private let axisParameter = EffectParameter.choice("axis", "Direction", [
    ("up", "Up"), ("down", "Down"), ("around", "Around"), ("across", "Side to side"), ("front", "Front to back"),
], "up")

extension Effect {
    static let rainbow = builtIn(id: "rainbow", name: "Rainbow", parameters: [
        axisParameter,
        .range("spread", "Rainbows across the tree", 0.25, 4, 0.25, 1),
        .range("cycles", "Speed (cycles per loop)", -4, 4, 1, 1),
        .range("saturation", "Saturation", 0, 1, 0.05, 1),
    ]) { o in
        let axis = o.axis("axis"), spread = o.number("spread"), cycles = o.number("cycles"), saturation = o.number("saturation")
        return { p, t in hsv(axis(p) * spread - t * cycles, saturation, 1) }
    }
}
