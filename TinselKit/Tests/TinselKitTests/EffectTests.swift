import Foundation
import Testing
import TinselKit

@Test func valuesEncodeAsPlainNumbersAndStrings() throws {
    let options: EffectOptions = ["width": .number(0.25), "color": .text("#ff2a6d")]
    let json = try JSONEncoder().encode(options)
    #expect(try JSONSerialization.jsonObject(with: json) as? NSDictionary == ["width": 0.25, "color": "#ff2a6d"])
    #expect(try JSONDecoder().decode(EffectOptions.self, from: json) == options)
}
