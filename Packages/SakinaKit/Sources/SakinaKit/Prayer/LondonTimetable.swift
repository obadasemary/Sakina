import Foundation

public enum LondonTimetable {
    private typealias Knot = (day: Int, minutes: Double)

    private static let charingCross = PrayerLocation(
        latitude: 51.5073, longitude: -0.12755,
        timeZoneID: "Europe/London", countryCode: "GB", displayName: "London"
    )
    private static let radiusKilometers = 30.0
    private static let horizonAngle = 50.0 / 60
    private static let firstDayOfMonth = [0, 31, 60, 91, 121, 152, 182, 213, 244, 274, 305, 335]

    private static let fajrBeforeSunrise: [Knot] = [
        (0, 97), (77, 97), (91, 92), (113, 94), (165, 121), (173, 120), (221, 99),
        (243, 92), (255, 92), (273, 88), (321, 102), (353, 102), (365, 97),
    ]
    private static let ishaAfterMaghrib: [Knot] = [
        (0, 97), (30, 97), (34, 94), (89, 77), (135, 70), (159, 79), (167, 81),
        (183, 73), (209, 63), (269, 77), (295, 85), (311, 91), (333, 97), (365, 97),
    ]

    public static func isFollowed(at location: PrayerLocation, settings: PrayerSettings) -> Bool {
        settings.isAutomatic && location.kilometers(to: charingCross) <= radiusKilometers
    }

    static func times(on day: DateComponents, hanafiAsr: Bool) -> [SakinaPrayer: Date]? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        guard
            let month = day.month, let dayOfMonth = day.day, firstDayOfMonth.indices.contains(month - 1),
            let midnight = utc.date(from: DateComponents(year: day.year, month: month, day: dayOfMonth))
        else { return nil }

        let midday = midnight.addingTimeInterval(43200)
        let declination = SolarPosition(at: midday).declination
        let latitude = charingCross.latitude.radians
        let noon = 720 - 4 * charingCross.longitude - equationOfTime(at: midday)

        func minutesFromNoon(toAltitude altitude: Double) -> Double {
            let cosine = (sin(altitude) - sin(latitude) * sin(declination)) / (cos(latitude) * cos(declination))
            return 4 * acos(cosine).degrees
        }

        let horizon = minutesFromNoon(toAltitude: -horizonAngle.radians)
        let asrAltitude = atan(1 / ((hanafiAsr ? 2 : 1) + tan(latitude - declination)))
        let sunrise = (noon - horizon - 3).rounded()
        let maghrib = (noon + horizon + 3).rounded()
        let index = firstDayOfMonth[month - 1] + dayOfMonth - 1
        let minutes: [SakinaPrayer: Double] = [
            .fajr: sunrise - gap(on: index, in: fajrBeforeSunrise),
            .sunrise: sunrise,
            .dhuhr: (noon + 5).rounded(),
            .asr: (noon + minutesFromNoon(toAltitude: asrAltitude) + 2).rounded(),
            .maghrib: maghrib,
            .isha: maghrib + gap(on: index, in: ishaAfterMaghrib),
        ]
        return minutes.mapValues { midnight.addingTimeInterval($0 * 60) }
    }

    private static func equationOfTime(at date: Date) -> Double {
        let century = (date.timeIntervalSince1970 / 86400 + 2_440_587.5 - 2_451_545) / 36525
        let longitude = (280.4664567 + 36000.76982779 * century).radians
        let anomaly = (357.5291092 + 35999.0502909 * century).radians
        let eccentricity = 0.016708634 - 0.000042037 * century
        let node = (125.04 - 1934.136 * century).radians
        let obliquity = (23.439291 - 0.0130042 * century + 0.00256 * cos(node)).radians
        let y = pow(tan(obliquity / 2), 2)
        let angle = y * sin(2 * longitude)
            - 2 * eccentricity * sin(anomaly)
            + 4 * eccentricity * y * sin(anomaly) * cos(2 * longitude)
            - y * y * sin(4 * longitude) / 2
            - 5 * eccentricity * eccentricity * sin(2 * anomaly) / 4
        return 4 * angle.degrees
    }

    private static func gap(on day: Int, in knots: [Knot]) -> Double {
        let next = knots.firstIndex { $0.day > day } ?? knots.count - 1
        let (start, end) = (knots[next - 1], knots[next])
        let progress = Double(day - start.day) / Double(end.day - start.day)
        return (start.minutes + (end.minutes - start.minutes) * progress).rounded()
    }
}
