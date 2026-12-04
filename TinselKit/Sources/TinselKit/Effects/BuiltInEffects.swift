import Foundation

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

    static let twinkle = builtIn(id: "twinkle", name: "Twinkle", parameters: [
        .color("base", "Base", "#0a1d5c"),
        .color("sparkle", "Sparkle", "#fff4d6"),
        .choice("rainbow", "Rainbow sparkles", [("no", "No"), ("yes", "Yes")], "no"),
        .range("sharpness", "Sparkle shortness", 1, 40, 1, 14),
        .range("speed", "Sparkles per loop", 1, 6, 1, 2),
    ]) { o in
        let base = o.color("base"), sparkle = o.color("sparkle"), rainbow = o.text("rainbow") == "yes"
        let sharpness = o.number("sharpness"), speed = o.number("speed")
        return { p, t in
            let r1 = seeded(p.index), r2 = seeded(p.index + 1000), r3 = seeded(p.index + 2000)
            let cycles = 1 + floor(r1 * speed)
            let k = pow(max(0, sin(tau * (t * cycles + r2))), sharpness)
            return mix(base, rainbow ? hsv(r3) : sparkle, k)
        }
    }

    static let pulse = builtIn(id: "pulse", name: "Pulse", parameters: [
        .color("color", "Ring", "#00e5ff"),
        .color("background", "Background", "#1a0033"),
        .range("rings", "Rings", 1, 6, 1, 2),
        .range("width", "Ring width", 0.05, 0.8, 0.05, 0.3),
        .range("cycles", "Speed (rings per loop)", -4, 4, 1, 1),
        .range("height", "Centre height", 0, 1, 0.05, 0.5),
    ]) { o in
        let color = o.color("color"), background = o.color("background"), rings = o.number("rings")
        let width = o.number("width"), cycles = o.number("cycles"), height = o.number("height")
        return { p, t in
            let d = jsHypot(p.x, (p.y - height) * 2, p.z) / 1.6
            return mix(background, color, band((d - t * cycles / rings) * rings, width))
        }
    }

    static let gradient = builtIn(id: "gradient", name: "Gradient", parameters: [
        .color("top", "Top", "#ffd166"),
        .color("middle", "Middle", "#ef476f"),
        .color("bottom", "Bottom", "#3a0ca3"),
        .range("breathe", "Breathing", 0, 1, 0.05, 0.3),
        .range("cycles", "Breaths per loop", 1, 4, 1, 1),
    ]) { o in
        let top = o.color("top"), middle = o.color("middle"), bottom = o.color("bottom")
        let breathe = o.number("breathe"), cycles = o.number("cycles")
        return { p, t in
            let h = smooth(clamp01(p.y))
            let c = h < 0.5 ? mix(bottom, middle, h * 2) : mix(middle, top, h * 2 - 1)
            return scale(c, 1 - breathe * (0.5 - 0.5 * cos(tau * t * cycles)))
        }
    }
}
