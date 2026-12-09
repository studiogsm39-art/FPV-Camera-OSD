import UIKit
import AVFoundation

final class MainViewController: UIViewController {

    private let cameraService = CameraService()
    private let telemetryService = TelemetryService()
    private let osdOverlayView = OSDOverlayView()

    private let recordButton: UIButton = {
        let button = UIButton(type: .custom)
        button.layer.borderColor = UIColor.white.cgColor
        button.layer.borderWidth = 2.0
        button.layer.cornerRadius = 24.0
        button.backgroundColor = UIColor.red.withAlphaComponent(0.8)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    private let permissionWarningLabel: UILabel = {
        let label = UILabel()
        label.text = "НЕТ ДОСТУПА К КАМЕРЕ\nРазрешите доступ в Настройки -> Конфиденциальность -> Камера"
        label.textColor = .yellow
        label.textAlignment = .center
        label.numberOfLines = 0
        label.font = UIFont.monospacedSystemFont(ofSize: 14, weight: .bold)
        label.isHidden = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    override var prefersStatusBarHidden: Bool {
        return true
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .landscapeRight
    }

    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation {
        return .landscapeRight
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        setupUI()
        setupTelemetry()
        setupCamera()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        telemetryService.startUpdates()
        cameraService.startSession()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        telemetryService.stopUpdates()
        cameraService.stopSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        cameraService.previewLayer.frame = view.bounds
        osdOverlayView.frame = view.bounds
    }

    private func setupUI() {
        // Подключаем слой видеокамеры
        view.layer.addSublayer(cameraService.previewLayer)

        view.addSubview(osdOverlayView)
        view.addSubview(recordButton)
        view.addSubview(permissionWarningLabel)

        recordButton.addTarget(self, action: #selector(recordButtonTapped), for: .touchUpInside)

        NSLayoutConstraint.activate([
            recordButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            recordButton.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            recordButton.widthAnchor.constraint(equalToConstant: 48),
            recordButton.heightAnchor.constraint(equalToConstant: 48),

            permissionWarningLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            permissionWarningLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            permissionWarningLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            permissionWarningLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40)
        ])
    }

    private func setupCamera() {
        cameraService.delegate = self
        cameraService.checkPermissionsAndSetup { [weak self] success in
            guard let self = self else { return }
            if !success {
                self.permissionWarningLabel.isHidden = false
            } else {
                self.permissionWarningLabel.isHidden = true
            }
        }
    }

    private func setupTelemetry() {
        telemetryService.delegate = self
    }

    @objc private func recordButtonTapped() {
        recordButton.isUserInteractionEnabled = false
        cameraService.toggleRecording()
    }
}

// MARK: - CameraServiceDelegate
extension MainViewController: CameraServiceDelegate {
    func cameraService(_ service: CameraService, didChangeRecordingState isRecording: Bool) {
        recordButton.isUserInteractionEnabled = true
        osdOverlayView.setRecordingState(isRecording)

        UIView.animate(withDuration: 0.2) {
            if isRecording {
                self.recordButton.transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
                self.recordButton.layer.cornerRadius = 6
                self.recordButton.backgroundColor = .red
            } else {
                self.recordButton.transform = .identity
                self.recordButton.layer.cornerRadius = 24.0
                self.recordButton.backgroundColor = UIColor.red.withAlphaComponent(0.8)
            }
        }
    }

    func cameraService(_ service: CameraService, didFinishRecordingTo url: URL, error: Error?) {
        if let error = error {
            showToast(message: "Ошибка записи: \(error.localizedDescription)")
        } else {
            showToast(message: "Видео сохранено в Фото")
        }
    }

    func cameraService(_ service: CameraService, didEncounterError error: Error) {
        showToast(message: error.localizedDescription)
    }

    private func showToast(message: String) {
        let label = UILabel()
        label.text = message
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        label.textAlignment = .center
        label.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        label.layer.cornerRadius = 8
        label.clipsToBounds = true
        label.frame = CGRect(x: view.bounds.midX - 120, y: view.bounds.height - 40, width: 240, height: 26)
        view.addSubview(label)

        UIView.animate(withDuration: 0.5, delay: 2.0, options: .curveEaseOut, animations: {
            label.alpha = 0.0
        }, completion: { _ in
            label.removeFromSuperview()
        })
    }
}

// MARK: - TelemetryServiceDelegate
extension MainViewController: TelemetryServiceDelegate {
    func telemetryService(_ service: TelemetryService, didUpdate data: TelemetryData) {
        osdOverlayView.updateTelemetry(data)
    }
}
