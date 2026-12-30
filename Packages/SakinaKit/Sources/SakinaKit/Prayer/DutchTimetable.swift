import Foundation

enum DutchTimetable {
    private static let fajrAngle = 18.0
    private static let ishaAngle = 17.0
    private static let earliestFajr = 90.0
    private static let latestIsha = 1290.0
    private static let refractionShare = 0.5

    static func times(
        on day: DateComponents, at location: PrayerLocation, hanafiAsr: Bool
    ) -> [SakinaPrayer: Date]? {
        guard let midnight = PublishedSun.midnightUTC(year: day.year, of: day) else { return nil }
        let sun = PublishedSun(
            midnightUTC: midnight, latitude: location.latitude, longitude: location.longitude
        )
        guard
            let sunrise = sun.minute(ofAngle: PublishedSun.horizonAngle, .dawn),
            let asr = sun.asr(hanafi: hanafiAsr, refractionShare: refractionShare),
            let maghrib = sun.minute(ofAngle: PublishedSun.horizonAngle, .dusk)
        else { return nil }
        let minutes: [SakinaPrayer: Double] = [
            .fajr: max(sun.minute(ofAngle: fajrAngle, .dawn) ?? earliestFajr, earliestFajr),
            .sunrise: sunrise,
            .dhuhr: sun.noon,
            .asr: asr,
            .maghrib: maghrib + PublishedSun.sunsetMargin,
            .isha: min(sun.minute(ofAngle: ishaAngle, .dusk) ?? latestIsha, latestIsha),
        ]
        return minutes.mapValues { midnight.addingTimeInterval($0.rounded() * 60) }
    }
}
