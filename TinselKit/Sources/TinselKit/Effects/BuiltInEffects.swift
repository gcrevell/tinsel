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

    static let sweep = builtIn(id: "sweep", name: "Sweep", parameters: [
        axisParameter,
        .color("color", "Band", "#ff2a6d"),
        .color("background", "Background", "#05060f"),
        .range("width", "Band width", 0.05, 0.8, 0.05, 0.25),
        .range("bands", "Bands", 1, 5, 1, 1),
        .range("cycles", "Speed (passes per loop)", 1, 6, 1, 1),
    ]) { o in
        let axis = o.axis("axis"), color = o.color("color"), background = o.color("background")
        let width = o.number("width"), bands = o.number("bands"), cycles = o.number("cycles")
        return { p, t in mix(background, color, band((axis(p) - t * cycles) * bands, width)) }
    }

    static let spiral = builtIn(id: "spiral", name: "Spiral", parameters: [
        .color("color", "Stripe", "#ffffff"),
        .color("background", "Between stripes", "#e0102f"),
        .range("arms", "Stripes", 1, 8, 1, 3),
        .range("twist", "Twist", -6, 6, 0.5, 2.5),
        .range("width", "Stripe width", 0.1, 0.9, 0.05, 0.45),
        .range("cycles", "Speed (turns per loop)", -4, 4, 1, 1),
    ]) { o in
        let color = o.color("color"), background = o.color("background"), arms = o.number("arms")
        let twist = o.number("twist"), width = o.number("width"), cycles = o.number("cycles")
        return { p, t in mix(background, color, band((p.angle + p.y * twist / arms - t * cycles / arms) * arms, width)) }
    }
}
