struct DiyanetPoint {
    typealias Coordinate = (latitude: Double, longitude: Double)

    private static let cityRadiusKilometers = 5.0
    private static let suburbRadiusKilometers = 15.0
    private static let cityTolerance = 0.01
    private static let localTolerance = 0.03
    private static let maghribMargin = 0.5

    static let towns: [String: [(city: Coordinate, point: Coordinate)]] = [
        "AT": [
            ((48.2082, 16.3738), (48.2082, 16.3438)),
            ((47.0707, 15.4395), (47.0807, 15.4145)),
            ((48.3069, 14.2858), (48.3069, 14.3708)),
            ((47.8095, 13.055), (47.8195, 13.045)),
            ((47.2692, 11.4041), (47.2692, 11.4041)),
            ((46.6247, 14.3053), (46.6247, 14.3053)),
            ((48.2036, 15.6239), (48.2036, 15.6089)),
            ((47.5031, 9.7471), (47.5131, 9.7221)),
        ],
        "DE": [
            ((52.52, 13.405), (52.52, 13.375)),
            ((53.5511, 9.9937), (53.5611, 10.0087)),
            ((48.1374, 11.5755), (48.1374, 11.5655)),
            ((50.9375, 6.9603), (50.9375, 6.9203)),
            ((50.1109, 8.6821), (50.1309, 8.6521)),
            ((48.7758, 9.1829), (48.7958, 9.1829)),
            ((51.2277, 6.7735), (51.2477, 6.7785)),
            ((51.5136, 7.4653), (51.5086, 7.4703)),
            ((51.4556, 7.0116), (51.4606, 7.0016)),
            ((53.0793, 8.8017), (53.0893, 8.8017)),
            ((52.3759, 9.732), (52.3909, 9.717)),
            ((51.3397, 12.3731), (51.3997, 12.3681)),
            ((51.0504, 13.7373), (51.0604, 13.7223)),
            ((49.4521, 11.0767), (49.4521, 11.0417)),
            ((50.7753, 6.0839), (50.7653, 6.0189)),
            ((47.999, 7.8421), (47.989, 7.8321)),
            ((54.3233, 10.1228), (54.3183, 10.1078)),
            ((54.0924, 12.0991), (54.0924, 12.0991)),
            ((51.3127, 9.4797), (51.3127, 9.4497)),
            ((49.7913, 9.9534), (49.7913, 9.9234)),
            ((49.2402, 6.9969), (49.2302, 6.9819)),
            ((47.6779, 9.1732), (47.6779, 9.1582)),
            ((54.7937, 9.4469), (54.7937, 9.4169)),
        ],
        "DK": [
            ((55.6761, 12.5683), (55.6861, 12.5583)),
            ((56.1629, 10.2039), (56.1479, 10.1589)),
            ((55.4038, 10.4024), (55.3938, 10.3674)),
            ((57.0488, 9.9217), (57.0388, 9.8967)),
        ],
        "SE": [
            ((59.3293, 18.0686), (59.3293, 18.0336)),
            ((57.7089, 11.9746), (57.7189, 11.9896)),
            ((55.605, 13.0038), (55.595, 12.9988)),
            ((59.8586, 17.6389), (59.8636, 17.6339)),
            ((59.6099, 16.5448), (59.6199, 16.5448)),
            ((59.2753, 15.2134), (59.2703, 15.1934)),
            ((58.4108, 15.6214), (58.5008, 15.6214)),
            ((56.0465, 12.6945), (56.0465, 12.6945)),
            ((58.5877, 16.1924), (58.5877, 16.1624)),
            ((57.7826, 14.1618), (57.7826, 14.1618)),
            ((63.8258, 20.263), (63.8358, 20.223)),
            ((55.7047, 13.191), (55.7147, 13.176)),
            ((57.721, 12.9401), (57.721, 12.9251)),
            ((60.6749, 17.1413), (60.6799, 17.1113)),
            ((67.8558, 20.2253), (67.8558, 20.2003)),
        ],
    ]

    let latitude: Double
    let longitude: Double
    private let place: Coordinate
    private let sources: [(point: Coordinate, tolerance: Double)]
    private let isExact: Bool

    init(at location: PrayerLocation) {
        latitude = location.latitude
        longitude = location.longitude
        place = (latitude, longitude)
        sources = []
        isExact = true
    }

    init(nearestTo location: PrayerLocation) {
        place = (location.latitude, location.longitude)
        isExact = false
        let nearest = Self.towns[location.countryCode?.uppercased() ?? "", default: []]
            .map { (point: $0.point, distance: location.kilometers(to: Self.location($0.city, like: location))) }
            .min { $0.distance < $1.distance }
        let local = (point: place, tolerance: Self.localTolerance)
        if let nearest, nearest.distance <= Self.cityRadiusKilometers {
            (latitude, longitude) = nearest.point
            sources = [(nearest.point, Self.cityTolerance)]
        } else {
            (latitude, longitude) = place
            if let nearest, nearest.distance <= Self.suburbRadiusKilometers {
                sources = [local, (nearest.point, Self.cityTolerance)]
            } else {
                sources = [local]
            }
        }
    }

    func north(year: Int, day: Int) -> DiyanetYear.Day? {
        guard let here = Self.day(day, of: year, at: (latitude, longitude)) else { return nil }
        guard !isExact else { return here }
        let days = sources.flatMap { source in
            [-source.tolerance, 0, source.tolerance].compactMap {
                Self.day(day, of: year, at: (source.point.latitude + $0, source.point.longitude))
            }
        }
        let local = Self.day(day, of: year, at: place) ?? here
        return DiyanetYear.Day(
            fajr: days.map(\.fajr).reduce(here.fajr, min),
            sunrise: here.sunrise,
            maghrib: max(here.maghrib, local.maghrib + Self.maghribMargin),
            isha: days.map(\.isha).reduce(here.isha, max)
        )
    }

    private static func location(_ coordinate: Coordinate, like other: PrayerLocation) -> PrayerLocation {
        PrayerLocation(
            latitude: coordinate.latitude, longitude: coordinate.longitude,
            timeZoneID: other.timeZoneID, countryCode: other.countryCode, displayName: ""
        )
    }

    private static func day(_ day: Int, of year: Int, at point: Coordinate) -> DiyanetYear.Day? {
        DiyanetYear(year: year, latitude: point.latitude, longitude: point.longitude)?.day(day)
    }
}
