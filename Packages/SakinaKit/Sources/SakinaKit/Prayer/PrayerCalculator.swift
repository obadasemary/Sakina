import Adhan
import Foundation

public enum SakinaPrayer: String, CaseIterable, Codable, Sendable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha
}

public struct PrayerSettings: Codable, Equatable, Sendable {
    public var preset: PrayerMethodPreset
    public var hanafiAsr: Bool
    public var offsetsMinutes: [SakinaPrayer: Int]
    public var hijriDayOffset: Int
    public var isAutomatic: Bool

    public init(
        preset: PrayerMethodPreset = .muslimWorldLeague,
        hanafiAsr: Bool = false,
        offsetsMinutes: [SakinaPrayer: Int] = [:],
        hijriDayOffset: Int = 0,
        isAutomatic: Bool = false
    ) {
        self.preset = preset
        self.hanafiAsr = hanafiAsr
        self.offsetsMinutes = offsetsMinutes
        self.hijriDayOffset = hijriDayOffset
        self.isAutomatic = isAutomatic
    }
}

public struct PrayerLocation: Codable, Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public var timeZoneID: String
    public var countryCode: String?
    public var displayName: String

    public init(
        latitude: Double,
        longitude: Double,
        timeZoneID: String,
        countryCode: String?,
        displayName: String
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneID = timeZoneID
        self.countryCode = countryCode
        self.displayName = displayName
    }

    public func nearest(in cities: [PrayerLocation], withinKilometers limit: Double) -> PrayerLocation? {
        cities
            .filter { $0.timeZoneID == timeZoneID }
            .map { (city: $0, distance: kilometers(to: $0)) }
            .filter { $0.distance <= limit }
            .min { $0.distance < $1.distance }?
            .city
    }

    func kilometers(to other: PrayerLocation) -> Double {
        let radians = Double.pi / 180
        let latitudes = (latitude * radians, other.latitude * radians)
        let halfLatitude = sin((latitudes.1 - latitudes.0) / 2)
        let halfLongitude = sin((other.longitude - longitude) * radians / 2)
        let chord = halfLatitude * halfLatitude
            + cos(latitudes.0) * cos(latitudes.1) * halfLongitude * halfLongitude
        return 2 * 6371 * asin(min(1, chord.squareRoot()))
    }
}

public struct DayPrayerTimes: Equatable, Sendable {
    public let day: DateComponents
    public let times: [SakinaPrayer: Date]

    public init(day: DateComponents, times: [SakinaPrayer: Date]) {
        self.day = day
        self.times = times
    }
}

public enum PrayerCalculator {
    private static let highestLibraryLatitude = 47.0

    public static func times(
        on day: DateComponents,
        at location: PrayerLocation,
        settings: PrayerSettings
    ) -> DayPrayerTimes {
        let coordinates = Coordinates(latitude: location.latitude, longitude: location.longitude)

        var parameters = isRamadan(day, at: location, hijriDayOffset: settings.hijriDayOffset)
            ? settings.preset.ramadanParameters
            : settings.preset.parameters
        parameters.madhab = settings.hanafiAsr ? .hanafi : .shafi
        parameters.adjustments = combined(parameters.adjustments, with: settings.offsetsMinutes)
        var fajrParameters = parameters
        fajrParameters.rounding = settings.preset.fajrRounding(inMonth: day.month)

        guard
            let solarDay = solarDay(for: day, at: location),
            let midnight = midnightUTC(of: solarDay)
        else {
            return DayPrayerTimes(day: day, times: [:])
        }

        let twilight = abs(location.latitude) > highestLibraryLatitude
            ? Twilight(midnightUTC: midnight, latitude: location.latitude, longitude: location.longitude)
            : nil

        let north = solarDay.year.flatMap {
            DiyanetYear(year: $0, latitude: location.latitude, longitude: location.longitude)
        }?.day(DiyanetYear.index(of: midnight))
        let diyanet = DiyanetSolver(midnightUTC: midnight, latitude: location.latitude, longitude: location.longitude)

        func diyanetTimes() -> [SakinaPrayer: Date]? {
            diyanet.times(
                parameters: parameters, offsetsMinutes: settings.offsetsMinutes, twilight: twilight, north: north
            )
        }

        if settings.preset == .turkey, let times = diyanetTimes() {
            return DayPrayerTimes(day: day, times: times)
        }

        parameters.highLatitudeRule = twilight == nil ? .middleOfTheNight : .twilightAngle
        fajrParameters.highLatitudeRule = parameters.highLatitudeRule
        guard
            let prayers = PrayerTimes(coordinates: coordinates, date: solarDay, calculationParameters: parameters),
            let estimatedFajr = fajrParameters.rounding == parameters.rounding
                ? prayers.fajr
                : PrayerTimes(coordinates: coordinates, date: solarDay, calculationParameters: fajrParameters)?.fajr
        else {
            return DayPrayerTimes(day: day, times: north == nil ? [:] : diyanetTimes() ?? [:])
        }

        var times: [SakinaPrayer: Date] = [
            .fajr: estimatedFajr,
            .sunrise: prayers.sunrise,
            .dhuhr: prayers.dhuhr,
            .asr: prayers.asr,
            .maghrib: prayers.maghrib,
            .isha: prayers.isha,
        ]
        let hasIshaAngle = parameters.ishaInterval == 0
        let trueFajr = twilight?.time(ofAngle: parameters.fajrAngle, .dawn)
        let trueIsha = hasIshaAngle ? twilight?.time(ofAngle: parameters.ishaAngle, .dusk) : nil
        if let trueFajr {
            times[.fajr] = minute(of: trueFajr, adding: parameters.adjustments.fajr, rounding: fajrParameters.rounding)
        }
        if let trueIsha {
            times[.isha] = minute(of: trueIsha, adding: parameters.adjustments.isha, rounding: parameters.rounding)
        }

        if let north {
            func follow(_ prayer: SakinaPrayer, _ minute: Double) {
                times[prayer] = diyanet.time(ofMinute: minute, adding: settings.offsetsMinutes[prayer, default: 0])
            }
            let needsFajr = settings.isAutomatic || (twilight != nil && trueFajr == nil)
            let needsIsha = settings.isAutomatic || (twilight != nil && trueIsha == nil)
            if needsFajr {
                follow(.fajr, north.fajr)
            }
            if hasIshaAngle, needsIsha {
                follow(.isha, north.isha)
            }
            if north.isNightHeld, needsFajr {
                follow(.sunrise, north.sunrise)
                follow(.maghrib, north.maghrib)
                if !hasIshaAngle {
                    follow(.isha, north.maghrib + Double(parameters.ishaInterval))
                }
            }
        }
        return DayPrayerTimes(day: day, times: times)
    }

    private static func midnightUTC(of solarDay: DateComponents) -> Date? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        return utc.date(from: solarDay)
    }

    private static func minute(of time: Date, adding adjustment: Int, rounding: Rounding) -> Date {
        let minutes = time.timeIntervalSince1970 / 60 + Double(adjustment)
        return Date(timeIntervalSince1970: (rounding == .up ? minutes.rounded(.up) : minutes.rounded()) * 60)
    }

    private static func combined(
        _ preset: PrayerAdjustments,
        with offsets: [SakinaPrayer: Int]
    ) -> PrayerAdjustments {
        PrayerAdjustments(
            fajr: preset.fajr + (offsets[.fajr] ?? 0),
            sunrise: preset.sunrise + (offsets[.sunrise] ?? 0),
            dhuhr: preset.dhuhr + (offsets[.dhuhr] ?? 0),
            asr: preset.asr + (offsets[.asr] ?? 0),
            maghrib: preset.maghrib + (offsets[.maghrib] ?? 0),
            isha: preset.isha + (offsets[.isha] ?? 0)
        )
    }

    private static func isRamadan(
        _ day: DateComponents, at location: PrayerLocation, hijriDayOffset: Int
    ) -> Bool {
        guard let noon = localNoon(of: day, at: location) else { return false }
        return HijriDate.components(
            for: noon, timeZone: timeZone(of: location), dayOffset: hijriDayOffset
        ).month == 9
    }

    private static func timeZone(of location: PrayerLocation) -> TimeZone {
        TimeZone(identifier: location.timeZoneID) ?? .gmt
    }

    private static func localNoon(of day: DateComponents, at location: PrayerLocation) -> Date? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone(of: location)
        return local.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))
    }

    private static func solarDay(for day: DateComponents, at location: PrayerLocation) -> DateComponents? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt

        guard let localNoon = localNoon(of: day, at: location) else { return nil }
        let meanSolarNoon = localNoon.addingTimeInterval(location.longitude / 15 * 3600)
        return utc.dateComponents([.year, .month, .day], from: meanSolarNoon)
    }
}
