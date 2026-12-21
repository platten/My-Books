import AVFoundation
import SwiftUI
import UIKit

struct BarcodeScannerView: UIViewRepresentable {
    let onScan: @Sendable (String) -> Void
    let onPermissionDenied: @Sendable () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan, onPermissionDenied: onPermissionDenied)
    }

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .black
        context.coordinator.attach(to: container)
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    func dismantleUIView(_ uiView: UIView, context: Context) {
        context.coordinator.stop()
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
        private let onScan: @Sendable (String) -> Void
        private let onPermissionDenied: @Sendable () -> Void
        private let sessionQueue = DispatchQueue(label: "com.platten.my-books.scanner")
        private var session: AVCaptureSession?
        private var lastScanDate = Date.distantPast
        private var isRunning = false

        init(onScan: @escaping @Sendable (String) -> Void, onPermissionDenied: @escaping @Sendable () -> Void) {
            self.onScan = onScan
            self.onPermissionDenied = onPermissionDenied
            super.init()
        }

        func attach(to container: UIView) {
            DispatchQueue.main.async { [weak container, weak self] in
                guard let container, let self else { return }
                switch AVCaptureDevice.authorizationStatus(for: .video) {
                case .authorized:
                    self.startSession(in: container)
                case .notDetermined:
                    AVCaptureDevice.requestAccess(for: .video) { granted in
                        DispatchQueue.main.async {
                            if granted { self.startSession(in: container) }
                            else { self.onPermissionDenied() }
                        }
                    }
                default:
                    self.onPermissionDenied()
                }
            }
        }

        private func startSession(in container: UIView) {
            let session = AVCaptureSession()
            session.sessionPreset = .high
            guard let device = AVCaptureDevice.default(
                .builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else { return }
            session.addInput(input)
            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else { return }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: sessionQueue)
            output.metadataObjectTypes = [.ean13, .ean8]
            self.session = session
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.videoGravity = .resizeAspectFill
            layer.frame = container.bounds
            container.layer.addSublayer(layer)
            start()
        }

        func start() {
            guard let session, !isRunning else { return }
            isRunning = true
            session.startRunning()
        }

        func stop() {
            guard let session, isRunning else { return }
            isRunning = false
            session.stopRunning()
        }

        func metadataOutput(
            _ output: AVCaptureMetadataOutput,
            didOutput metadataObjects: [AVMetadataObject],
            from connection: AVCaptureConnection
        ) {
            let now = Date()
            guard now.timeIntervalSince(lastScanDate) > 1.5 else { return }
            for object in metadataObjects {
                guard let codeObject = object as? AVMetadataMachineReadableCodeObject,
                      let rawValue = codeObject.stringValue,
                      let normalized = ISBNValidator.normalize(rawValue) else { continue }
                lastScanDate = now
                onScan(normalized)
                return
            }
        }
    }
}
