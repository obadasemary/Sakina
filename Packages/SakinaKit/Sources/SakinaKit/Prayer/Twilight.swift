import Foundation

struct SolarPosition {
    let declination: Double
    let equationOfTime: Double

    init(at date: Date) {
        let julianDay = date.timeIntervalSince1970 / 86400 + 2_440_587.5
        let century = (julianDay - 2_451_545) / 36525
        let meanLongitude = 280.4664567 + 36000.76983 * century
        let anomaly = (357.52911 + 35999.05029 * century).radians
        let node = (125.04 - 1934.136 * century).radians
        let center = (1.914602 - 0.004817 * century) * sin(anomaly)
            + 0.019993 * sin(2 * anomaly)
            + 0.000289 * sin(3 * anomaly)
        let nutation = -0.00478 * sin(node)
        let apparentLongitude = (meanLongitude + center - 0.00569 + nutation).radians
        let obliquity = (23.439291 - 0.0130042 * century + 0.00256 * cos(node)).radians
        let rightAscension = atan2(cos(obliquity) * sin(apparentLongitude), cos(apparentLongitude)).degrees

        declination = asin(sin(obliquity) * sin(apparentLongitude))
        equationOfTime = 4 * remainder(
            meanLongitude - 0.0057183 + nutation * cos(obliquity) - rightAscension, 360
        )
    }
}

struct Twilight {
    enum Side: Double {
        case dawn = -1
        case dusk = 1
    }

    private static let steps = 25

    private let midnight: Date
    private let latitude: Double
    private let longitude: Double
    private let noon: Date

    init(midnightUTC: Date, latitude: Double, longitude: Double) {
        midnight = midnightUTC
        self.latitude = latitude.radians
        self.longitude = longitude
        let meanNoon = midnightUTC.addingTimeInterval((720 - 4 * longitude) * 60)
        noon = meanNoon.addingTimeInterval(-SolarPosition(at: meanNoon).equationOfTime * 60)
    }

    func time(ofAngle angle: Double, _ side: Side) -> Date? {
        let target = -angle.radians
        var dark = noon.addingTimeInterval(side.rawValue * 43200)
        var light = noon
        guard altitude(at: dark) <= target else { return nil }
        for _ in 0..<Self.steps {
            let middle = dark.addingTimeInterval(light.timeIntervalSince(dark) / 2)
            if altitude(at: middle) <= target {
                dark = middle
            } else {
                light = middle
            }
        }
        return dark
    }

    private func altitude(at date: Date) -> Double {
        let sun = SolarPosition(at: date)
        let minutes = date.timeIntervalSince(midnight) / 60 + 4 * longitude + sun.equationOfTime
        let hourAngle = (minutes / 4 - 180).radians
        return asin(
            sin(latitude) * sin(sun.declination) + cos(latitude) * cos(sun.declination) * cos(hourAngle)
        )
    }
}

extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}
