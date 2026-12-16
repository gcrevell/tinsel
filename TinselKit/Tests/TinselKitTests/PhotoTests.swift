import Foundation
import Testing
@testable import TinselKit

struct PhotoTests {
    @Test func readsACameraFrameIntoAColorPhotoHalfAsWideAndHigh() {
        let brightness: [UInt8] = [
            100, 100, 50, 50, 0, 99,
            100, 100, 50, 54, 0, 99,
            9, 9, 9, 9, 9, 99,
        ]
        let differences: [UInt8] = [128, 128, 178, 108, 7, 99]
        let photo = brightness.withUnsafeBytes { brightness in
            differences.withUnsafeBytes { differences in
                Photo(brightness: brightness, bytesPerRow: 6, differences: differences, differenceBytesPerRow: 6, width: 5, height: 3)
            }
        }
        #expect((photo.width, photo.height) == (2, 1))
        #expect(photo.pixels == [100, 100, 100, 20, 51, 144])
    }
}
