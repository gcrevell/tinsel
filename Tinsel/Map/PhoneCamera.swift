import AVFoundation
import CoreMotion
import Synchronization
import TinselKit

/// The back camera. At the start of each scan it holds the picture upright and locks exposure and white balance,
/// so the lights are the only change between that scan's photos. Focus is left alone, since the room is too dark to
/// focus on while every LED is off.
final class PhoneCamera: NSObject, MappingCamera, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    static var isAvailable: Bool { AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil }

    let session = AVCaptureSession()
    /// Live sends a new frame on its next tick, up to a thirtieth of a second later, the light takes a moment more,
    /// and the camera may still be exposing a frame it started before.
    let settle = Duration.milliseconds(150)
    var fieldOfView: Double { seen.withLock { $0 } }
    private let seen = Mutex(60.0)
    private let motion = CMMotionManager()
    private let requests = PhotoRequests()
    private let queue = DispatchQueue(label: "PhoneCamera")
    // Only used on `queue`.
    private var device: AVCaptureDevice?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var isHeld = false
    /// When the scan's exposure took hold. Frames taken before then aren't used.
    private var heldFrom = 0.0

    /// Asks for the camera the first time, then starts it if it isn't running.
    func start() async throws {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            throw LightError("Tinsel can't use the camera. Turn on Camera for Tinsel in Settings, then try again.")
        }
        try await onQueue {
            if self.device == nil { try self.configure() }
            if !self.session.isRunning { self.session.startRunning() }
            if self.motion.isDeviceMotionAvailable, !self.motion.isDeviceMotionActive { self.motion.startDeviceMotionUpdates() }
        }
    }

    func photo(scan: Int) async throws -> Photo {
        try await start()
        try await onQueue { try self.hold() }
        let host = CMClockGetHostTimeClock()
        let now = CMSyncConvertTime(CMClockGetTime(host), from: host, to: session.synchronizationClock ?? host)
        return try await requests.photo(after: now.seconds)
    }

    /// Holds the picture upright again at the next photo, for a new scan.
    func newScan() {
        queue.async { self.isHeld = false }
    }

    func stop() {
        queue.async {
            self.session.stopRunning()
            self.motion.stopDeviceMotionUpdates()
        }
    }

    private func onQueue(_ work: @escaping @Sendable () throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async { done.resume(with: Result(catching: work)) }
        }
    }

    private func hold() throws {
        guard !isHeld, let device else { return }
        if let angle = rotation?.videoRotationAngleForHorizonLevelCapture,
            let connection = session.outputs.first?.connection(with: .video), connection.isVideoRotationAngleSupported(angle)
        {
            connection.videoRotationAngle = angle
        }
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        let format = device.activeFormat
        seen.withLock { $0 = Double(format.videoFieldOfView) }
        let duration = min(max(CMTime(value: 1, timescale: 60), format.minExposureDuration), format.maxExposureDuration)
        heldFrom = .infinity
        device.setExposureModeCustom(duration: duration, iso: min(max(200, format.minISO), format.maxISO)) { time in
            self.queue.async { self.heldFrom = time.seconds }
        }
        if device.isWhiteBalanceModeSupported(.locked) { device.whiteBalanceMode = .locked }
        isHeld = true
    }

    private func configure() throws {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            throw LightError("This device has no back camera to map with.")
        }
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        output.setSampleBufferDelegate(self, queue: queue)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1280x720
        guard session.canAddInput(input), session.canAddOutput(output) else {
            throw LightError("Another app is using the camera. Close it, then try again.")
        }
        session.addInput(input)
        session.addOutput(output)
        (self.device, rotation) = (device, AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil))
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = sampleBuffer.presentationTimeStamp.seconds
        guard time >= heldFrom, let buffer = sampleBuffer.imageBuffer else { return }
        let down = motion.deviceMotion.map { Self.down(gravity: $0.gravity) }
        requests.deliver(frameAt: time) {
            CVPixelBufferLockBaseAddress(buffer, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
            func plane(_ index: Int) -> (bytes: UnsafeRawBufferPointer, bytesPerRow: Int) {
                let bytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(buffer, index)
                let count = bytesPerRow * CVPixelBufferGetHeightOfPlane(buffer, index)
                return (UnsafeRawBufferPointer(start: CVPixelBufferGetBaseAddressOfPlane(buffer, index), count: count), bytesPerRow)
            }
            let (brightness, differences) = (plane(0), plane(1))
            var photo = Photo(
                brightness: brightness.bytes, bytesPerRow: brightness.bytesPerRow, differences: differences.bytes,
                differenceBytesPerRow: differences.bytesPerRow, width: CVPixelBufferGetWidthOfPlane(buffer, 0),
                height: CVPixelBufferGetHeightOfPlane(buffer, 0))
            photo.down = down
            return photo
        }
    }

    /// Which way `gravity`, from the phone's motion sensors, points in a photo. Photos are turned a quarter turn at a
    /// time to keep the horizon level, so in the picture it's whichever quarter turn of it points most nearly down.
    static func down(gravity: CMAcceleration) -> SIMD3<Double> {
        let upright = SIMD2(gravity.x, -gravity.y)
        let turns = [upright, SIMD2(-upright.y, upright.x), -upright, SIMD2(upright.y, -upright.x)]
        let down = SIMD3(turns.max { $0.y < $1.y }!, -gravity.z)
        return down / (down * down).sum().squareRoot()
    }
}
