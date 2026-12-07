import UIKit

final class OSDOverlayView: UIView {

    private let horizonView = HorizonView()
    private let crosshairLayer = CAShapeLayer()

    // OSD элементы
    private let speedLabel = UILabel()
    private let altitudeLabel = UILabel()
    private let homeDistanceLabel = UILabel()
    private let flightModeLabel = UILabel()
    private let recIndicatorView = UIView()
    private let recLabel = UILabel()
    private let batteryLabel = UILabel()

    private var recBlinkTimer: Timer?
    private let osdColor = UIColor(red: 0.0, green: 1.0, blue: 0.4, alpha: 0.95)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        setupUI()
    }

    private func setupUI() {
        addSubview(horizonView)
        setupCrosshair()

        // Настройка меток OSD
        setupLabel(flightModeLabel, size: 13, alignment: .left)
        setupLabel(speedLabel, size: 16, alignment: .left)
        setupLabel(altitudeLabel, size: 16, alignment: .right)
        setupLabel(homeDistanceLabel, size: 13, alignment: .right)
        setupLabel(batteryLabel, size: 13, alignment: .right)
        setupLabel(recLabel, size: 13, alignment: .left)

        flightModeLabel.text = "MODE: AIR (BIKE)"
        speedLabel.text = "SPD: 0.0 KM/H"
        altitudeLabel.text = "ALT: 0.0 M"
        homeDistanceLabel.text = "SAT: NO FIX"
        batteryLabel.text = "BAT: 100%"

        recIndicatorView.backgroundColor = .red
        recIndicatorView.layer.cornerRadius = 4
        recIndicatorView.isHidden = true
        addSubview(recIndicatorView)

        recLabel.text = "REC"
        recLabel.textColor = .red
        recLabel.isHidden = true

        [flightModeLabel, speedLabel, altitudeLabel, homeDistanceLabel, batteryLabel, recLabel].forEach {
            addSubview($0)
        }
    }

    private func setupLabel(_ label: UILabel, size: CGFloat, alignment: NSTextAlignment) {
        label.font = UIFont.monospacedDigitSystemFont(ofSize: size, weight: .bold)
        label.textColor = osdColor
        label.textAlignment = alignment
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.9
        label.layer.shadowRadius = 1.5
        label.layer.shadowOffset = CGSize(width: 1, height: 1)
    }

    private func setupCrosshair() {
        crosshairLayer.strokeColor = osdColor.cgColor
        crosshairLayer.fillColor = UIColor.clear.cgColor
        crosshairLayer.lineWidth = 1.5
        crosshairLayer.shadowColor = UIColor.black.cgColor
        crosshairLayer.shadowOpacity = 0.8
        crosshairLayer.shadowOffset = CGSize(width: 1, height: 1)
        layer.addSublayer(crosshairLayer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        horizonView.frame = bounds

        let pad: CGFloat = 20.0
        let safeTop: CGFloat = 16.0
        let safeBottom: CGFloat = bounds.height - 35.0

        // Прицел по центру
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let path = UIBezierPath()
        path.move(to: CGPoint(x: center.x - 8, y: center.y))
        path.addLine(to: CGPoint(x: center.x + 8, y: center.y))
        path.move(to: CGPoint(x: center.x, y: center.y - 8))
        path.addLine(to: CGPoint(x: center.x, y: center.y + 8))
        crosshairLayer.path = path.cgPath

        // Верхняя панель
        recIndicatorView.frame = CGRect(x: pad, y: safeTop + 3, width: 8, height: 8)
        recLabel.frame = CGRect(x: pad + 14, y: safeTop, width: 60, height: 15)
        flightModeLabel.frame = CGRect(x: pad + 80, y: safeTop, width: 150, height: 15)
        batteryLabel.frame = CGRect(x: bounds.width - pad - 120, y: safeTop, width: 120, height: 15)

        // Нижняя/боковая панель
        speedLabel.frame = CGRect(x: pad, y: bounds.midY - 10, width: 160, height: 24)
        altitudeLabel.frame = CGRect(x: bounds.width - pad - 160, y: bounds.midY - 10, width: 160, height: 24)
        homeDistanceLabel.frame = CGRect(x: bounds.width - pad - 140, y: safeBottom, width: 140, height: 20)
    }

    func updateTelemetry(_ data: TelemetryData) {
        horizonView.updatePosition(roll: data.roll, pitch: data.pitch)

        speedLabel.text = String(format: "SPD: %4.1f KM/H", data.speedKmH)

        if data.hasBaroFix {
            altitudeLabel.text = String(format: "ALT: %+5.1f M", data.relativeAltitudeM)
        } else {
            altitudeLabel.text = "ALT: --- M"
        }

        batteryLabel.text = "BAT: \(data.batteryPercentage)%"
        homeDistanceLabel.text = data.hasGPSFix ? "GPS: 3D FIX" : "GPS: SEARCH"
        homeDistanceLabel.textColor = data.hasGPSFix ? osdColor : .yellow
    }

    func setRecordingState(_ isRecording: Bool) {
        recIndicatorView.isHidden = !isRecording
        recLabel.isHidden = !isRecording

        if isRecording {
            flightModeLabel.text = "MODE: ARMED"
            flightModeLabel.textColor = .red
            recBlinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.recIndicatorView.alpha = self.recIndicatorView.alpha == 1.0 ? 0.0 : 1.0
            }
        } else {
            recBlinkTimer?.invalidate()
            recBlinkTimer = nil
            flightModeLabel.text = "MODE: AIR (BIKE)"
            flightModeLabel.textColor = osdColor
            recIndicatorView.alpha = 1.0
        }
    }
}
