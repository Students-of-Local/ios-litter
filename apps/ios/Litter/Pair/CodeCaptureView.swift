import AVFoundation
import SwiftUI

struct CodeCaptureView: UIViewRepresentable {
    let found: (String) -> Void
    let failed: (String) -> Void

    func makeUIView(context: Context) -> CapturePreview {
        let preview = CapturePreview(frame: .zero)
        preview.found = found
        do {
            try preview.start()
        } catch {
            let message = error.localizedDescription
            let failed = failed
            Task { failed(message) }
        }
        return preview
    }

    func updateUIView(_ preview: CapturePreview, context: Context) {
        preview.found = found
    }

    static func dismantleUIView(_ preview: CapturePreview, coordinator: ()) {
        preview.stop()
    }
}

private final class CaptureRig: @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.sigkitten.litter.camera")

    func start() {
        queue.async { self.session.startRunning() }
    }

    func stop() {
        queue.async { self.session.stopRunning() }
    }
}

final class CapturePreview: UIView, AVCaptureMetadataOutputObjectsDelegate {
    var found: (String) -> Void = { _ in }
    private let rig = CaptureRig()
    private var rotation: AVCaptureDevice.RotationCoordinator?

    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    func start() throws {
        guard let camera = AVCaptureDevice.default(for: .video), let preview = layer as? AVCaptureVideoPreviewLayer else {
            throw CaptureFailure()
        }
        let input = try AVCaptureDeviceInput(device: camera)
        let output = AVCaptureMetadataOutput()
        guard rig.session.canAddInput(input), rig.session.canAddOutput(output) else { throw CaptureFailure() }
        rig.session.addInput(input)
        rig.session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        preview.session = rig.session
        preview.videoGravity = .resizeAspectFill
        rotation = AVCaptureDevice.RotationCoordinator(device: camera, previewLayer: preview)
        rig.start()
    }

    func stop() {
        rig.stop()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let rotation, let connection = (layer as? AVCaptureVideoPreviewLayer)?.connection else { return }
        let angle = rotation.videoRotationAngleForHorizonLevelPreview
        if connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
    }

    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        let codes = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        guard let link = codes.first else { return }
        MainActor.assumeIsolated { found(link) }
    }
}

private struct CaptureFailure: LocalizedError {
    var errorDescription: String? { "The camera could not be started. Paste the link instead." }
}
