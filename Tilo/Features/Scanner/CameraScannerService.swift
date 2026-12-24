//
//  CameraScannerService.swift
//  Tilo
//
//  Live camera capture and on-device Vision OCR. Frames never leave the device.
//

@preconcurrency import AVFoundation
import CoreImage
import Foundation
import UIKit
import Vision

enum CameraAccessState: Equatable {
    case notDetermined
    case authorised
    case denied
    case unavailable
}

/// Captures preview frames, throttles Vision OCR, and exposes torch control.
final class CameraScannerService: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()

    var onObservations: (([PriceOCRObservation]) -> Void)?
    var onFrozenImage: ((UIImage) -> Void)?
    var onTorchAvailabilityChanged: ((Bool) -> Void)?

    private let sessionQueue = DispatchQueue(label: "app.tilo.camera.session")
    private let videoQueue = DispatchQueue(label: "app.tilo.camera.video")
    private let videoOutput = AVCaptureVideoDataOutput()
    private var captureDevice: AVCaptureDevice?
    private var isConfigured = false
    private var isRecognising = false
    private var lastRecognitionTime: CFTimeInterval = 0
    private let recognitionInterval: CFTimeInterval = 0.28 // ~3.5 frames per second
    private var latestPixelBuffer: CVPixelBuffer?
    private let imageContext = CIContext(options: [.useSoftwareRenderer: false])

    var isTorchAvailable: Bool {
        if let captureDevice {
            return captureDevice.hasTorch
        }
        return Self.defaultBackCameraHasTorch
    }

    static var defaultBackCameraHasTorch: Bool {
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video)
        return device?.hasTorch == true
    }

    static var hasCameraHardware: Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
            || AVCaptureDevice.default(for: .video) != nil
    }

    static func currentAccessState() -> CameraAccessState {
        guard hasCameraHardware else { return .unavailable }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .authorised
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    static func requestAccess() async -> CameraAccessState {
        guard hasCameraHardware else { return .unavailable }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        return granted ? .authorised : .denied
    }

    func start() {
        sessionQueue.async { [weak self] in
            self?.configureIfNeeded()
            guard let self, self.isConfigured, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.setTorch(false)
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    func setTorch(_ enabled: Bool) {
        sessionQueue.async { [weak self] in
            guard let device = self?.captureDevice, device.hasTorch else { return }
            do {
                try device.lockForConfiguration()
                if enabled, device.isTorchModeSupported(.on) {
                    try device.setTorchModeOn(level: 0.7)
                } else if device.isTorchModeSupported(.off) {
                    device.torchMode = .off
                }
                device.unlockForConfiguration()
            } catch {
                debugLog("Torch could not be updated: \(error.localizedDescription)")
            }
        }
    }

    /// Captures the most recent preview frame so the traveller can freeze a busy menu.
    func captureFreezeFrame() {
        videoQueue.async { [weak self] in
            guard let self, let buffer = self.latestPixelBuffer else { return }
            guard let image = self.image(from: buffer) else { return }
            DispatchQueue.main.async {
                self.onFrozenImage?(image)
            }
        }
    }

    // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        latestPixelBuffer = pixelBuffer

        let now = CACurrentMediaTime()
        guard !isRecognising, now - lastRecognitionTime >= recognitionInterval else { return }

        isRecognising = true
        lastRecognitionTime = now
        recogniseText(in: pixelBuffer)
    }

    // MARK: - Private

    private func configureIfNeeded() {
        guard !isConfigured else { return }
        guard Self.hasCameraHardware else { return }

        session.beginConfiguration()
        session.sessionPreset = .high

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }

        session.addInput(input)
        captureDevice = device

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)

        guard session.canAddOutput(videoOutput) else {
            session.commitConfiguration()
            return
        }

        session.addOutput(videoOutput)

        if let connection = videoOutput.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        session.commitConfiguration()
        isConfigured = true

        let torchAvailable = captureDevice?.hasTorch == true
        DispatchQueue.main.async { [weak self] in
            self?.onTorchAvailabilityChanged?(torchAvailable)
        }
    }

    private func recogniseText(in pixelBuffer: CVPixelBuffer) {
        let request = VNRecognizeTextRequest { [weak self] request, error in
            defer {
                self?.videoQueue.async { self?.isRecognising = false }
            }

            if let error {
                debugLog("Vision OCR failed: \(error.localizedDescription)")
                self?.videoQueue.async { self?.isRecognising = false }
                return
            }

            let observations = (request.results as? [VNRecognizedTextObservation] ?? []).compactMap { observation -> PriceOCRObservation? in
                guard let candidate = observation.topCandidates(1).first else { return nil }
                let box = observation.boundingBox
                return PriceOCRObservation(
                    text: candidate.string,
                    confidence: Double(candidate.confidence),
                    boundingBox: PriceNormalisedRect(
                        x: box.origin.x,
                        y: box.origin.y,
                        width: box.size.width,
                        height: box.size.height
                    )
                )
            }

            DispatchQueue.main.async {
                self?.onObservations?(observations)
            }
        }

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-GB", "en-US"]

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            isRecognising = false
            debugLog("Vision request failed: \(error.localizedDescription)")
        }
    }

    private func image(from pixelBuffer: CVPixelBuffer) -> UIImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = imageContext.createCGImage(ciImage, from: ciImage.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}
