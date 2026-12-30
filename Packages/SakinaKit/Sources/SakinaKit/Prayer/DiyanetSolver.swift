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
        twilight: Twilight? = nil,
        north: DiyanetYear.Day? = nil
    ) -> [SakinaPrayer: Date]? {
        let solved = north.map { minutes(parameters: parameters, north: $0) }
            ?? minutes(parameters: parameters, twilight: twilight)
        guard let minutes = solved else { return nil }
        return Dictionary(uniqueKeysWithValues: minutes.map { prayer, minute in
            (prayer, time(ofMinute: minute, adding: offsetsMinutes[prayer, default: 0]))
        })
    }

    private func time(ofMinute minute: Double, adding offset: Int) -> Date {
        midnight.addingTimeInterval((minute.rounded() + Double(offset)) * 60)
    }

    private func minutes(parameters: CalculationParameters, north: DiyanetYear.Day) -> [SakinaPrayer: Double] {
        let dhuhr = noon + Self.margin(.dhuhr)
        let asr = minutesFromNoon(toAltitude: asrAltitude(parameters.madhab)).map { noon + $0 + Self.margin(.asr) }
        return [
            .fajr: north.fajr,
            .sunrise: north.sunrise,
            .dhuhr: dhuhr,
            .asr: abs(latitude - declination) < .pi / 2 ? max(dhuhr, asr ?? dhuhr) : dhuhr,
            .maghrib: north.maghrib,
            .isha: north.isha,
        ]
    }

    private static func margin(_ prayer: SakinaPrayer) -> Double {
        Double(methodAdjustments[prayer, default: 0])
    }

    private func asrAltitude(_ madhab: Madhab) -> Double {
        atan(1 / ((madhab == .hanafi ? 2 : 1) + tan(abs(latitude - declination))))
    }

    private func minutes(parameters: CalculationParameters, twilight: Twilight?) -> [SakinaPrayer: Double]? {
        guard
            let horizon = minutesFromNoon(toAltitude: -Self.horizonAngle.radians),
            let asr = minutesFromNoon(toAltitude: asrAltitude(parameters.madhab))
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
            .sunrise: noon - horizon + Self.margin(.sunrise),
            .dhuhr: noon + Self.margin(.dhuhr),
            .asr: noon + asr + Self.margin(.asr),
            .maghrib: noon + horizon + Self.margin(.maghrib),
            .isha: minute(ofAngle: parameters.ishaAngle, .dusk),
        ]
    }

    private func minutesFromNoon(toAltitude altitude: Double) -> Double? {
        let cosine = (sin(altitude) - sin(latitude) * sin(declination)) / (cos(latitude) * cos(declination))
        guard abs(cosine) <= 1 else { return nil }
        return 4 * acos(cosine).degrees
    }
}
