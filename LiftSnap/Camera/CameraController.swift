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

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored var onPhoto: ((UIImage) -> Void)?
    @ObservationIgnored var onVideo: ((URL) -> Void)?

    @ObservationIgnored private let photoOutput = AVCapturePhotoOutput()
    @ObservationIgnored private let movieOutput = AVCaptureMovieFileOutput()
    @ObservationIgnored private let queue = DispatchQueue(label: "liftsnap.camera")
    @ObservationIgnored private var configured = false
    @ObservationIgnored private var photoDelegate: PhotoDelegate?
    @ObservationIgnored private var movieDelegate: MovieDelegate?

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
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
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
        configured = true
        state = .running
        let session = session
        queue.async { session.startRunning() }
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
