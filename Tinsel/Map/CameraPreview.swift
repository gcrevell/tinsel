import AVFoundation
import SwiftUI

/// What the camera sees, kept level as the phone turns, and fitted to the view like `FoundSpots`.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview.videoGravity = .resizeAspect
        view.preview.session = session
        view.keepLevel()
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        private var rotation: AVCaptureDevice.RotationCoordinator?
        private var turning: NSKeyValueObservation?

        func keepLevel() {
            guard let device = (preview.session?.inputs.first as? AVCaptureDeviceInput)?.device else { return }
            let rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: preview)
            turning = rotation.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak self] rotation, _ in
                let angle = rotation.videoRotationAngleForHorizonLevelPreview
                DispatchQueue.main.async { self?.preview.connection?.videoRotationAngle = angle }
            }
            self.rotation = rotation
        }
    }
}
