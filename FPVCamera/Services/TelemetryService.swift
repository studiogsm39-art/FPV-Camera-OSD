import Foundation
import CoreMotion
import CoreLocation
import UIKit

struct TelemetryData {
    var roll: Double = 0.0          // Крен в радианах
    var pitch: Double = 0.0         // Тангаж в радианах
    var speedKmH: Double = 0.0      // Скорость по GPS
    var relativeAltitudeM: Double = 0.0 // Относительная высота в метрах
    var batteryPercentage: Int = 100 // Заряд батареи iPhone
    var hasGPSFix: Bool = false
    var hasBaroFix: Bool = false
}

protocol TelemetryServiceDelegate: AnyObject {
    func telemetryService(_ service: TelemetryService, didUpdate data: TelemetryData)
}

final class TelemetryService: NSObject {

    weak var delegate: TelemetryServiceDelegate?

    private let motionManager = CMMotionManager()
    private let altimeter = CMAltimeter()
    private let locationManager = CLLocationManager()
    private var telemetryData = TelemetryData()

    override init() {
        super.init()
        setupLocationManager()
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    private func setupLocationManager() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = kCLDistanceFilterNone
        locationManager.activityType = .fitness
    }

    func startUpdates() {
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()

        // 60 Гц опрос датчиков положения
        if motionManager.isDeviceMotionAvailable {
            motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
            motionManager.startDeviceMotionUpdates(using: .xArbitraryCorrectedZVertical, to: .main) { [weak self] motion, _ in
                guard let self = self, let motion = motion else { return }
                self.processDeviceMotion(motion)
            }
        }

        // Высота по барометру
        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, error in
                guard let self = self, let data = data, error == nil else { return }
                self.telemetryData.relativeAltitudeM = data.relativeAltitude.doubleValue
                self.telemetryData.hasBaroFix = true
                self.notifyDelegate()
            }
        } else {
            telemetryData.hasBaroFix = false
        }
    }

    func stopUpdates() {
        locationManager.stopUpdatingLocation()
        motionManager.stopDeviceMotionUpdates()
        altimeter.stopRelativeAltitudeUpdates()
    }

    private func processDeviceMotion(_ motion: CMDeviceMotion) {
        let gravity = motion.gravity

        // В ориентации Landscape Right (кнопка Home справа):
        // Ось экрана X направлена вдоль короткой грани вниз (+X = низ)
        // Ось экрана Y направлена вдоль длинной грани вправо (+Y = право)
        // Тангаж (Pitch): наклон носа вперед/назад (-gravity.z)
        let roll = atan2(gravity.y, gravity.x)
        let clampedZ = max(-1.0, min(1.0, -gravity.z))
        let pitch = asin(clampedZ)

        telemetryData.roll = roll
        telemetryData.pitch = pitch
        updateBattery()
        notifyDelegate()
    }

    private func updateBattery() {
        let level = UIDevice.current.batteryLevel
        telemetryData.batteryPercentage = level < 0 ? 100 : Int(level * 100)
    }

    private func notifyDelegate() {
        delegate?.telemetryService(self, didUpdate: telemetryData)
    }
}

extension TelemetryService: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        telemetryData.hasGPSFix = (location.horizontalAccuracy >= 0 && location.horizontalAccuracy < 50.0)

        if location.speed >= 0 {
            telemetryData.speedKmH = location.speed * 3.6
        } else {
            telemetryData.speedKmH = 0.0
        }
        notifyDelegate()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        telemetryData.hasGPSFix = false
        telemetryData.speedKmH = 0.0
        notifyDelegate()
    }
}
