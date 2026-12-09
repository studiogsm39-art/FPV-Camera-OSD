import Foundation
import AVFoundation
import Photos

protocol CameraServiceDelegate: AnyObject {
    func cameraService(_ service: CameraService, didChangeRecordingState isRecording: Bool)
    func cameraService(_ service: CameraService, didFinishRecordingTo url: URL, error: Error?)
    func cameraService(_ service: CameraService, didEncounterError error: Error)
}

final class CameraService: NSObject {

    weak var delegate: CameraServiceDelegate?

    private let captureSession = AVCaptureSession()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let sessionQueue = DispatchQueue(label: "com.fpv.camera.sessionQueue")

    let previewLayer: AVCaptureVideoPreviewLayer

    var isRecording: Bool {
        return movieOutput.isRecording
    }

    override init() {
        self.previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        self.previewLayer.videoGravity = .resizeAspectFill
        super.init()
    }

    // Запрос прав и асинхронный запуск
    func checkPermissionsAndSetup(completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            requestAudioPermission { [weak self] in
                self?.configureSession(completion: completion)
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard granted else {
                    DispatchQueue.main.async { completion(false) }
                    return
                }
                self?.requestAudioPermission {
                    self?.configureSession(completion: completion)
                }
            }
        case .denied, .restricted:
            DispatchQueue.main.async { completion(false) }
        @unknown default:
            DispatchQueue.main.async { completion(false) }
        }
    }

    private func requestAudioPermission(completion: @escaping () -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            completion()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { _ in
                completion()
            }
        default:
            completion()
        }
    }

    private func configureSession(completion: @escaping (Bool) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            self.captureSession.beginConfiguration()
            self.captureSession.sessionPreset = .hd1920x1080

            // 1. Настройка видео-сенсора iPhone 7 (задняя широкоугольная камера)
            guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
                  self.captureSession.canAddInput(videoInput) else {
                self.captureSession.commitConfiguration()
                DispatchQueue.main.async { completion(false) }
                return
            }
            self.captureSession.addInput(videoInput)

            // 2. Аудио-вход
            if let audioDevice = AVCaptureDevice.default(for: .audio),
               let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
               self.captureSession.canAddInput(audioInput) {
                self.captureSession.addInput(audioInput)
            }

            // 3. Вывод файла для записи
            if self.captureSession.canAddOutput(self.movieOutput) {
                self.captureSession.addOutput(self.movieOutput)

                if let connection = self.movieOutput.connection(with: .video) {
                    if connection.isVideoOrientationSupported {
                        connection.videoOrientation = .landscapeRight
                    }
                    if connection.isVideoStabilizationSupported {
                        connection.preferredVideoStabilizationMode = .cinematic
                    }
                }
            }

            self.captureSession.commitConfiguration()

            // 4. Запуск сессии после успешной конфигурации
            self.captureSession.startRunning()

            DispatchQueue.main.async {
                // Синхронизация ориентации превью-слоя с экраном
                if self.previewLayer.connection?.isVideoOrientationSupported == true {
                    self.previewLayer.connection?.videoOrientation = .landscapeRight
                }
                completion(self.captureSession.isRunning)
            }
        }
    }

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self, !self.captureSession.isRunning else { return }
            self.captureSession.startRunning()
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self, self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
        }
    }

    func toggleRecording() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            } else {
                let tempURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension("mov")

                if let connection = self.movieOutput.connection(with: .video),
                   connection.isVideoOrientationSupported {
                    connection.videoOrientation = .landscapeRight
                }

                self.movieOutput.startRecording(to: tempURL, recordingDelegate: self)
            }
        }
    }

    private func saveToPhotoLibrary(fileURL: URL) {
        PHPhotoLibrary.requestAuthorization { status in
            guard status == .authorized || status == .limited else {
                try? FileManager.default.removeItem(at: fileURL)
                return
            }

            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL)
            }) { _, _ in
                try? FileManager.default.removeItem(at: fileURL)
            }
        }
    }
}

extension CameraService: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.cameraService(self, didChangeRecordingState: true)
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.cameraService(self, didChangeRecordingState: false)
            self.delegate?.cameraService(self, didFinishRecordingTo: outputFileURL, error: error)
        }
        if error == nil {
            saveToPhotoLibrary(fileURL: outputFileURL)
        } else {
            try? FileManager.default.removeItem(at: outputFileURL)
        }
    }
}
