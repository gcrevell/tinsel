public struct Gestalt: Decodable, Sendable, Equatable {
    public var deviceName: String
    public var ledCount: Int
    public var ledProfile: String?
    public var productCode: String?
    public var mac: String?
    public var uuid: String?

    public var bytesPerLED: Int { ledProfile == "RGBW" ? 4 : 3 }

    enum CodingKeys: String, CodingKey {
        case deviceName = "device_name"
        case ledCount = "number_of_led"
        case ledProfile = "led_profile"
        case productCode = "product_code"
        case mac, uuid
    }
}
