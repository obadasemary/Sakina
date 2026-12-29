import Adhan
import Foundation

struct DiyanetSolver {
    private static let horizonAngle = 50.0 / 60
    private static let methodAdjustments: [SakinaPrayer: Int] = [
        .sunrise: -7, .dhuhr: 5, .asr: 4, .maghrib: 7,
    ]

    private let midnight: Date
    private let latitude: Double
    private let declination: Double
    private let noon: Double

    init(midnightUTC: Date, latitude: Double, longitude: Double) {
        let sun = SolarPosition(at: midnightUTC)
        midnight = midnightUTC
        self.latitude = latitude.radians
        declination = sun.declination
        noon = 720 - 4 * longitude - sun.equationOfTime
    }

    func times(
        parameters: CalculationParameters,
        offsetsMinutes: [SakinaPrayer: Int],
        twilight: Twilight? = nil
    ) -> [SakinaPrayer: Date]? {
        guard let minutes = minutes(parameters: parameters, twilight: twilight) else { return nil }
        return Dictionary(uniqueKeysWithValues: minutes.map { prayer, minute in
            let adjustment = Self.methodAdjustments[prayer, default: 0] + offsetsMinutes[prayer, default: 0]
            return (prayer, midnight.addingTimeInterval((minute.rounded() + Double(adjustment)) * 60))
        })
    }

    private func minutes(parameters: CalculationParameters, twilight: Twilight?) -> [SakinaPrayer: Double]? {
        let shadowLength: Double = parameters.madhab == .hanafi ? 2 : 1
        let asrAltitude = atan(1 / (shadowLength + tan(abs(latitude - declination))))

        guard
            let horizon = minutesFromNoon(toAltitude: -Self.horizonAngle.radians),
            let asr = minutesFromNoon(toAltitude: asrAltitude)
        else { return nil }

        func minute(ofAngle angle: Double, _ side: Twilight.Side) -> Double {
            let reached = if let twilight {
                twilight.time(ofAngle: angle, side).map { $0.timeIntervalSince(midnight) / 60 }
            } else {
                minutesFromNoon(toAltitude: -angle.radians).map { noon + side.rawValue * $0 }
            }
            return reached ?? noon + side.rawValue * (horizon + (1440 - 2 * horizon) * angle / 60)
        }

        return [
            .fajr: minute(ofAngle: parameters.fajrAngle, .dawn),
            .sunrise: noon - horizon,
            .dhuhr: noon,
            .asr: noon + asr,
            .maghrib: noon + horizon,
            .isha: minute(ofAngle: parameters.ishaAngle, .dusk),
        ]
    }

    private func minutesFromNoon(toAltitude altitude: Double) -> Double? {
        let cosine = (sin(altitude) - sin(latitude) * sin(declination)) / (cos(latitude) * cos(declination))
        guard abs(cosine) <= 1 else { return nil }
        return 4 * acos(cosine).degrees
    }
}
