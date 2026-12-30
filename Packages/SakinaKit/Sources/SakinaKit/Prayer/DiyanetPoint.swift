struct DiyanetPoint {
    private static let townRadiusKilometers = 15.0
    private static let townTolerance = 0.01
    private static let countryTolerance = 0.03
    private static let maghribMargin = 0.5

    private static let towns: [String: [(latitude: Double, longitude: Double)]] = [
        "AT": [
            (47.5131, 9.7221), (47.0807, 15.4145), (47.2692, 11.4041), (46.6247, 14.3053), (48.3069, 14.3708),
            (47.8195, 13.0450), (48.2036, 15.6089), (48.2082, 16.3438),
        ],
        "DE": [
            (50.9375, 6.9203), (53.0893, 8.8017), (53.5611, 10.0087), (51.3997, 12.3681), (52.3909, 9.7170),
            (52.5200, 13.3750), (51.5086, 7.4703), (50.1309, 8.6521), (48.1374, 11.5655), (51.4606, 7.0016),
            (50.7653, 6.0189), (48.7958, 9.1829), (47.9890, 7.8321), (49.4521, 11.0417), (51.2477, 6.7785),
            (54.0924, 12.0991), (54.3183, 10.1078), (51.0604, 13.7223), (54.7937, 9.4169), (47.6779, 9.1582),
            (49.2302, 6.9819), (51.3127, 9.4497), (49.7913, 9.9234),
        ],
        "DK": [
            (57.0388, 9.8967), (56.1479, 10.1589), (55.3938, 10.3674), (55.6861, 12.5583),
        ],
        "SE": [
            (57.7189, 11.9896), (67.8558, 20.2003), (59.8636, 17.6339), (55.5950, 12.9988), (63.8358, 20.2230),
            (56.0465, 12.6945), (59.3293, 18.0336), (59.2703, 15.1934), (59.6199, 16.5448), (58.5008, 15.6214),
            (55.7147, 13.1760), (60.6799, 17.1113), (57.7210, 12.9251), (58.5877, 16.1624), (57.7826, 14.1618),
        ],
    ]

    let latitude: Double
    let longitude: Double
    private let tolerance: Double
    private let place: PrayerLocation

    init(at location: PrayerLocation) {
        latitude = location.latitude
        longitude = location.longitude
        tolerance = 0
        place = location
    }

    init(nearestTo location: PrayerLocation) {
        let towns = Self.towns[location.countryCode?.uppercased() ?? "", default: []].map { town in
            PrayerLocation(
                latitude: town.latitude, longitude: town.longitude,
                timeZoneID: location.timeZoneID, countryCode: location.countryCode, displayName: ""
            )
        }
        let town = location.nearest(in: towns, withinKilometers: Self.townRadiusKilometers)
        latitude = town?.latitude ?? location.latitude
        longitude = town?.longitude ?? location.longitude
        place = location
        tolerance = town == nil ? Self.countryTolerance : Self.townTolerance
    }

    func north(year: Int, day: Int) -> DiyanetYear.Day? {
        guard let here = self.day(day, of: year, at: latitude) else { return nil }
        guard tolerance > 0 else { return here }
        let days = [-tolerance, tolerance].compactMap { self.day(day, of: year, at: latitude + $0) } + [here]
        let local = DiyanetYear(year: year, latitude: place.latitude, longitude: place.longitude)?.day(day)
        return DiyanetYear.Day(
            fajr: days.map(\.fajr).min() ?? here.fajr,
            sunrise: here.sunrise,
            maghrib: max(here.maghrib, (local ?? here).maghrib + Self.maghribMargin),
            isha: days.map(\.isha).max() ?? here.isha
        )
    }

    private func day(_ day: Int, of year: Int, at latitude: Double) -> DiyanetYear.Day? {
        DiyanetYear(year: year, latitude: latitude, longitude: longitude)?.day(day)
    }
}
