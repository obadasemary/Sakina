import Foundation

struct PublishedSun {
    static let horizonAngle = 65.0 / 60
    static let sunsetMargin = 0.1

    private let midnight: Date
    private let latitude: Double
    private let twilight: Twilight

    init(midnightUTC: Date, latitude: Double, longitude: Double) {
        midnight = midnightUTC
        self.latitude = latitude.radians
        twilight = Twilight(midnightUTC: midnightUTC, latitude: latitude, longitude: longitude)
    }

    var noon: Double { minutes(of: twilight.noon) }

    func minute(ofAngle angle: Double, _ side: Twilight.Side) -> Double? {
        twilight.time(ofAngle: angle, side).map(minutes)
    }

    func asr(hanafi: Bool, refractionShare: Double) -> Double? {
        let declination = SolarPosition(at: twilight.noon).declination
        let altitude = atan(1 / ((hanafi ? 2 : 1) + tan(abs(latitude - declination)))).degrees
        let refraction = 1.02 / tan((altitude + 10.3 / (altitude + 5.11)).radians) / 60
        return minute(ofAngle: refractionShare * refraction - altitude, .dusk)
    }

    private func minutes(of date: Date) -> Double {
        date.timeIntervalSince(midnight) / 60
    }

    static func midnightUTC(year: Int?, of day: DateComponents) -> Date? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        return utc.date(from: DateComponents(year: year, month: day.month, day: day.day))
    }
}
