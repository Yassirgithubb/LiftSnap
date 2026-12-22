@preconcurrency import AVFoundation
import UIKit
import Observation

/// Owns the capture session. Tap = photo, hold = short clip (max 5 s).
@MainActor
@Observable
final class CameraController {
    enum State: Equatable { case idle, running, denied, unavailable }

    static let maxClipSeconds: Double = 5

    var state: State = .idle
    var isRecording = false
    var recordingStarted: Date?
    /// Zoom as people know it from the Camera app: 0.5 = ultra wide, 1 = main lens.
    var zoom: Double = 1
    /// Lowest zoom this phone supports (0.5 with an ultra-wide lens, otherwise 1).
    var minZoom: Double = 1
    var maxZoom: Double = 5

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored var onPhoto: ((UIImage) -> Void)?
    @ObservationIgnored var onVideo: ((URL) -> Void)?

    @ObservationIgnored private let photoOutput = AVCapturePhotoOutput()
    @ObservationIgnored private let movieOutput = AVCaptureMovieFileOutput()
    @ObservationIgnored private let queue = DispatchQueue(label: "liftsnap.camera")
    @ObservationIgnored private var configured = false
    @ObservationIgnored private var photoDelegate: PhotoDelegate?
    @ObservationIgnored private var movieDelegate: MovieDelegate?
    @ObservationIgnored private var device: AVCaptureDevice?
    /// Device zoom factor that equals "1×" (the main lens). 2 on phones with an ultra-wide lens.
    @ObservationIgnored private var mainLensFactor: Double = 1

    func start() {
        if configured {
            let session = session
            queue.async { if !session.isRunning { session.startRunning() } }
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { self.configure() } else { self.state = .denied }
                }
            }
        default:
            state = .denied
        }
    }

    func stop() {
        guard configured else { return }
        if movieOutput.isRecording { movieOutput.stopRecording() }
        let session = session
        queue.async { if session.isRunning { session.stopRunning() } }
    }

    private func configure() {
        // Virtual multi-lens cameras switch to the ultra-wide lens below "1×", so you can zoom out.
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInUltraWideCamera, .builtInWideAngleCamera],
            mediaType: .video, position: .back)
        let preferred: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera]
        let found = preferred.lazy.compactMap { type in discovery.devices.first { $0.deviceType == type } }.first
        guard let device = found ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            state = .unavailable
            return
        }
        session.beginConfiguration()
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
        if session.canAddOutput(movieOutput) { session.addOutput(movieOutput) }
        movieOutput.maxRecordedDuration = CMTime(seconds: Self.maxClipSeconds, preferredTimescale: 600)
        session.commitConfiguration()
        self.device = device
        let switchOver = device.virtualDeviceSwitchOverVideoZoomFactors.first.map { Double(truncating: $0) }
        mainLensFactor = (device.deviceType == .builtInWideAngleCamera ? nil : switchOver) ?? 1
        minZoom = 1 / mainLensFactor
        maxZoom = min(Double(device.maxAvailableVideoZoomFactor) / mainLensFactor, 10)
        setZoom(1)
        configured = true
        state = .running
        let session = session
        queue.async { session.startRunning() }
    }

    /// Sets the zoom (0.5 = ultra wide, 1 = main lens, 2 = 2×). `animated` ramps smoothly.
    func setZoom(_ value: Double, animated: Bool = false) {
        let clamped = min(max(value, minZoom), maxZoom)
        zoom = clamped
        guard let device else { return }
        let factor = CGFloat(clamped * mainLensFactor)
        let lo = device.minAvailableVideoZoomFactor, hi = device.maxAvailableVideoZoomFactor
        let target = min(max(factor, lo), hi)
        queue.async {
            guard (try? device.lockForConfiguration()) != nil else { return }
            if animated { device.ramp(toVideoZoomFactor: target, withRate: 8) } else { device.videoZoomFactor = target }
            device.unlockForConfiguration()
        }
    }

    private func portrait(_ output: AVCaptureOutput) {
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
    }

    func takePhoto() {
        guard state == .running, !isRecording else { return }
        portrait(photoOutput)
        let delegate = PhotoDelegate { [weak self] image in
            Task { @MainActor in
                self?.photoDelegate = nil
                if let image { self?.onPhoto?(image) }
            }
        }
        photoDelegate = delegate
        photoOutput.capturePhoto(with: AVCapturePhotoSettings(), delegate: delegate)
    }

    func startRecording() {
        guard state == .running, !movieOutput.isRecording else { return }
        portrait(movieOutput)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        let delegate = MovieDelegate { [weak self] url in
            Task { @MainActor in
                self?.movieDelegate = nil
                self?.isRecording = false
                self?.recordingStarted = nil
                if let url { self?.onVideo?(url) }
            }
        }
        movieDelegate = delegate
        isRecording = true
        recordingStarted = .now
        movieOutput.startRecording(to: url, recordingDelegate: delegate)
    }

    func stopRecording() {
        if movieOutput.isRecording { movieOutput.stopRecording() }
    }
}

private final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    let completion: (UIImage?) -> Void
    init(completion: @escaping (UIImage?) -> Void) { self.completion = completion }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        completion(photo.fileDataRepresentation().flatMap(UIImage.init(data:)))
    }
}

private final class MovieDelegate: NSObject, AVCaptureFileOutputRecordingDelegate {
    let completion: (URL?) -> Void
    init(completion: @escaping (URL?) -> Void) { self.completion = completion }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection], error: Error?) {
        if let error = error as NSError? {
            // Hitting the 5 s limit reports an error but the file is fine.
            let ok = error.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? false
            completion(ok ? outputFileURL : nil)
        } else {
            completion(outputFileURL)
        }
    }
}
