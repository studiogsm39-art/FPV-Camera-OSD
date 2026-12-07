import UIKit

final class HorizonView: UIView {

    private let horizonLineLayer = CAShapeLayer()
    private let ladderLayer = CAShapeLayer()
    private let containerLayer = CALayer()

    private let osdColor = UIColor(red: 0.0, green: 1.0, blue: 0.4, alpha: 0.9).cgColor
    private let shadowColor = UIColor.black.cgColor

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        setupLayers()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        setupLayers()
    }

    private func setupLayers() {
        layer.addSublayer(containerLayer)

        [horizonLineLayer, ladderLayer].forEach {
            $0.strokeColor = osdColor
            $0.fillColor = UIColor.clear.cgColor
            $0.lineWidth = 1.5
            $0.shadowColor = shadowColor
            $0.shadowOpacity = 0.8
            $0.shadowOffset = CGSize(width: 1, height: 1)
            $0.shadowRadius = 1.0
            containerLayer.addSublayer($0)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        containerLayer.frame = bounds
        drawHorizonElements()
    }

    private func drawHorizonElements() {
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let horizonWidth: CGFloat = 160.0

        // Линия горизонта с разрывом под прицел
        let horizonPath = UIBezierPath()
        horizonPath.move(to: CGPoint(x: center.x - horizonWidth / 2, y: center.y))
        horizonPath.addLine(to: CGPoint(x: center.x - 35, y: center.y))
        horizonPath.move(to: CGPoint(x: center.x + 35, y: center.y))
        horizonPath.addLine(to: CGPoint(x: center.x + horizonWidth / 2, y: center.y))
        horizonLineLayer.path = horizonPath.cgPath

        // Шкала тангажа (Ladder Steps: ±10°, ±20°)
        let ladderPath = UIBezierPath()
        let stepPixels: CGFloat = 40.0 // 10 градусов = 40 пикселей

        for i in [-2, -1, 1, 2] {
            let yOffset = center.y + CGFloat(i) * stepPixels
            let tickWidth: CGFloat = (abs(i) == 2) ? 30.0 : 45.0
            ladderPath.move(to: CGPoint(x: center.x - tickWidth, y: yOffset))
            ladderPath.addLine(to: CGPoint(x: center.x - tickWidth + 10, y: yOffset))
            ladderPath.move(to: CGPoint(x: center.x + tickWidth - 10, y: yOffset))
            ladderPath.addLine(to: CGPoint(x: center.x + tickWidth, y: yOffset))
        }
        ladderLayer.path = ladderPath.cgPath
    }

    func updatePosition(roll: Double, pitch: Double) {
        // Коэффициент смещения тангажа: 1 рад ~ 230 пикселей на экране iPhone 7
        let pitchPixelsPerRadian: CGFloat = 230.0
        let verticalOffset = CGFloat(pitch) * pitchPixelsPerRadian

        // Без неявных анимаций CoreAnimation для мгновенного отклика
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        var transform = CATransform3DIdentity
        transform = CATransform3DTranslate(transform, 0, verticalOffset, 0)
        transform = CATransform3DRotate(transform, CGFloat(-roll), 0, 0, 1)

        containerLayer.transform = transform
        CATransaction.commit()
    }
}
