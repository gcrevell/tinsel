import JavaScriptCore

extension Effect {
    static let code = Effect(id: "code", name: "Code", parameters: [
        EffectParameter(key: "source", label: "Function body", kind: .code, defaultValue: .text(defaultCode)),
    ]) { inputs, points, brightness throws(EffectError) in
        try CodeRenderer(source: straightened(inputs.text("source")), points: points, brightness: brightness).frame(at:)
    }
}

/// Undoes the quotes and dashes a phone's keyboard curls and joins as code is typed, which JavaScript can't read.
private func straightened(_ source: String) -> String {
    source.replacing(/[“”]/, with: "\"").replacing(/[‘’]/, with: "'").replacing("—", with: "--")
}

private let defaultCode = """
    // x, z: −1 to 1. y: 0 (floor) to 1 (top).
    // angle: 0 to 1 around the tree. t: 0 to 1 through the loop.
    // index: the LED's number across all lights.
    // hsv(h, s, v) gives [r, g, b]. Return [r, g, b], each 0 to 255.
    const wave = Math.sin((y * 3 + angle - t) * Math.PI * 2)
    return hsv(0.55 + 0.1 * wave, 1, wave > 0.4 ? 1 : 0.15)
    """

// Runs the whole frame inside JavaScript, so Swift calls in once per frame rather than once per LED.
private let frameScript = """
    (function (source, points, brightness) {
      const frac = (v) => v - Math.floor(v)
      function hsv(h, s = 1, v = 1) {
        h = frac(h) * 6
        const i = Math.floor(h)
        const f = h - i
        const p = v * (1 - s)
        const q = v * (1 - s * f)
        const u = v * (1 - s * (1 - f))
        const [r, g, b] = [[v, u, p], [q, v, p], [p, v, u], [p, q, v], [u, p, v], [v, p, q]][i % 6]
        return [r * 255, g * 255, b * 255]
      }
      const fn = new Function('x', 'y', 'z', 'angle', 't', 'index', 'hsv', source)
      const bytes = new Uint8Array(points.length / 5 * 3)
      return (t) => {
        for (let i = 0, j = 0; j < points.length; i += 3, j += 5) {
          const c = fn(points[j], points[j + 1], points[j + 2], points[j + 3], t, points[j + 4], hsv)
          if (!Array.isArray(c) || c.length < 3) throw new Error('The function has to return [r, g, b]')
          for (let k = 0; k < 3; k++) {
            const v = Number(c[k]) * brightness
            bytes[i + k] = Number.isFinite(v) ? Math.round(Math.min(255, Math.max(0, v))) : 0
          }
        }
        return bytes
      }
    })
    """

private final class CodeRenderer {
    private let context: JSContext
    private let render: JSValue

    init(source: String, points: [LEDPoint], brightness: Double) throws(EffectError) {
        context = JSContext()
        let ref = context.jsGlobalContextRef
        let values = points.flatMap { [$0.x, $0.y, $0.z, $0.angle, Double($0.index)] }
        let array = JSObjectMakeTypedArray(ref, kJSTypedArrayTypeFloat64Array, values.count, nil)
        values.withUnsafeBytes { values in
            guard let from = values.baseAddress, let to = JSObjectGetTypedArrayBytesPtr(ref, array, nil) else { return }
            to.copyMemory(from: from, byteCount: values.count)
        }
        let make = context.evaluateScript(frameScript)!
        render = try Self.call(make, [source, JSValue(jsValueRef: array, in: context)!, brightness], in: context)
    }

    func frame(at t: Double) throws(EffectError) -> [UInt8] {
        let ref = context.jsGlobalContextRef
        let array = JSValueToObject(ref, try Self.call(render, [t], in: context).jsValueRef, nil)
        guard let bytes = JSObjectGetTypedArrayBytesPtr(ref, array, nil) else { return [] }
        return Array(UnsafeRawBufferPointer(start: bytes, count: JSObjectGetTypedArrayByteLength(ref, array, nil)))
    }

    private static func call(_ function: JSValue, _ arguments: [Any], in context: JSContext) throws(EffectError) -> JSValue {
        context.exception = nil
        let result = function.call(withArguments: arguments)
        guard let exception = context.exception else { return result! }
        let message = exception.isObject ? exception.forProperty("message") : nil
        throw EffectError(message: message?.isUndefined == false ? message!.toString() : exception.toString())
    }
}
