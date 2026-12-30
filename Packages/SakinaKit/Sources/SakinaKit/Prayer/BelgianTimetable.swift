import Foundation

enum BelgianTimetable {
    private typealias Knot = (day: Int, minutes: Double)

    private static let tableYear = 2006
    private static let brussels = (latitude: 50.8503, longitude: 4.3517)
    private static let referenceLongitude = 4.4
    private static let twilightAngle = 18.0

    private static let earliestFajr: [Knot] = [
        (129, 84), (148, 84), (164, 68), (174, 68), (182, 75), (190, 84), (210, 84),
    ]
    private static let latestIsha: [Knot] = [
        (120, 1286), (139, 1286), (153, 1309), (161, 1320), (171, 1327), (177, 1327), (189, 1319),
        (199, 1305), (205, 1293), (222, 1293),
    ]

    static func times(
        on day: DateComponents, at location: PrayerLocation, hanafiAsr: Bool
    ) -> [SakinaPrayer: Date]? {
        guard
            let midnight = PublishedSun.midnightUTC(year: day.year, of: day),
            let tableMidnight = PublishedSun.midnightUTC(year: tableYear, of: day),
            let tableStart = PublishedSun.midnightUTC(year: tableYear, of: DateComponents(month: 1, day: 1))
        else { return nil }
        let sun = PublishedSun(
            midnightUTC: tableMidnight, latitude: brussels.latitude, longitude: brussels.longitude
        )
        let index = Int((tableMidnight.timeIntervalSince(tableStart) / 86400).rounded())
        let fajr = [sun.minute(ofAngle: twilightAngle, .dawn), limit(on: index, in: earliestFajr)]
        let isha = [sun.minute(ofAngle: twilightAngle, .dusk), limit(on: index, in: latestIsha)]
        guard
            let fajr = fajr.compactMap({ $0 }).max(),
            let sunrise = sun.minute(ofAngle: PublishedSun.horizonAngle, .dawn),
            let asr = sun.asr(hanafi: hanafiAsr, refractionShare: 1),
            let maghrib = sun.minute(ofAngle: PublishedSun.horizonAngle, .dusk),
            let isha = isha.compactMap({ $0 }).min()
        else { return nil }
        let minutes: [SakinaPrayer: Double] = [
            .fajr: fajr,
            .sunrise: sunrise,
            .dhuhr: sun.noon,
            .asr: asr,
            .maghrib: maghrib + PublishedSun.sunsetMargin,
            .isha: isha,
        ]
        let shift = (4 * (referenceLongitude - location.longitude)).rounded()
        return minutes.mapValues { midnight.addingTimeInterval(($0.rounded() + shift) * 60) }
    }

    private static func limit(on day: Int, in knots: [Knot]) -> Double? {
        guard let first = knots.first, let last = knots.last, (first.day...last.day).contains(day) else { return nil }
        let next = knots.firstIndex { $0.day > day } ?? knots.count - 1
        let (start, end) = (knots[next - 1], knots[next])
        let progress = Double(day - start.day) / Double(end.day - start.day)
        return start.minutes + (end.minutes - start.minutes) * progress
    }
}
