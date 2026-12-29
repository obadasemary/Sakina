import Foundation
@testable import SakinaKit
import Testing

struct HighLatitudeTests {
    private struct Timetable: Decodable {
        let city: String
        let lat: Double
        let lon: Double
        let tz: String
        let country: String
        let rows: [String]

        var location: PrayerLocation {
            PrayerLocation(latitude: lat, longitude: lon, timeZoneID: tz, countryCode: country, displayName: city)
        }
    }

    private static let cities = [
        "Belgrade", "Milan", "Paris", "London", "Amsterdam", "Berlin", "Hamburg", "Copenhagen", "Edinburgh",
        "Kirov", "Stockholm", "Oslo", "Helsinki", "Anchorage", "Trondheim", "Reykjavik", "Tromso",
    ]
    private static let automatic = PrayerSettings(isAutomatic: true)
    private static let diyanet = PrayerSettings(preset: .turkey)

    private func timetable(_ city: String) throws -> Timetable {
        let url = try #require(Bundle.module.url(
            forResource: "diyanet-high-latitude-2027", withExtension: "json", subdirectory: "Fixtures"
        ))
        let all = try JSONDecoder().decode([Timetable].self, from: Data(contentsOf: url))
        return try #require(all.first { $0.city == city })
    }

    private func calendar(_ timeZoneID: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZoneID))
        return calendar
    }

    private func times(
        _ month: Int, _ day: Int, at location: PrayerLocation, _ settings: PrayerSettings = PrayerSettings()
    ) -> [SakinaPrayer: Date] {
        PrayerCalculator.times(
            on: DateComponents(year: 2027, month: month, day: day), at: location, settings: settings
        ).times
    }

    private func minutesFromOfficial(
        _ prayer: SakinaPrayer, in table: Timetable, _ settings: PrayerSettings
    ) throws -> [(date: String, minutes: Double)] {
        let calendar = try calendar(table.tz)
        #expect(table.rows.count == 36)
        return try table.rows.map { row in
            let columns = row.split(separator: " ").map(String.init)
            let date = columns[0].split(separator: "-").compactMap { Int($0) }
            let clock = columns[1 + (try #require(SakinaPrayer.allCases.firstIndex(of: prayer)))]
                .split(separator: ":").compactMap { Int($0) }
            try #require(columns.count == 7 && date.count == 3 && clock.count == 2)
            let official = try #require(calendar.date(from: DateComponents(
                year: date[0], month: date[1], day: date[2], hour: clock[0], minute: clock[1]
            )))
            let ours = try #require(times(date[1], date[2], at: table.location, settings)[prayer])
            let minutes = ours.timeIntervalSince(official) / 60
            return (columns[0], remainder(minutes, 1440))
        }
    }

    @Test(arguments: cities, [automatic, diyanet])
    func fajrFollowsTheOfficialTableAllYear(city: String, settings: PrayerSettings) throws {
        for row in try minutesFromOfficial(.fajr, in: timetable(city), settings) {
            #expect((-2...1).contains(row.minutes), "\(city) \(row.date) \(row.minutes)")
        }
    }

    @Test(arguments: cities, [automatic, diyanet])
    func ishaFollowsTheOfficialTableAllYear(city: String, settings: PrayerSettings) throws {
        for row in try minutesFromOfficial(.isha, in: timetable(city), settings) {
            #expect((-1...1).contains(row.minutes), "\(city) \(row.date) \(row.minutes)")
        }
    }

    @Test(arguments: cities, [SakinaPrayer.sunrise, .dhuhr, .asr, .maghrib])
    func diyanetDayPrayersMatchTheOfficialTable(city: String, prayer: SakinaPrayer) throws {
        for row in try minutesFromOfficial(prayer, in: timetable(city), Self.diyanet) {
            #expect(abs(row.minutes) <= 2, "\(city) \(row.date) \(row.minutes)")
        }
    }

    @Test(arguments: ["Belgrade", "Paris", "London", "Berlin", "Stockholm"])
    func onlyFajrAndIshaFollowDiyanetWhereTheNightIsLongEnough(city: String) throws {
        let location = try timetable(city).location
        for month in 1...12 {
            let automatic = times(month, 21, at: location, Self.automatic)
            let chosen = times(month, 21, at: location)
            for prayer in [SakinaPrayer.sunrise, .dhuhr, .asr, .maghrib] {
                #expect(automatic[prayer] == chosen[prayer], "\(month) \(prayer)")
            }
        }
    }

    @Test(arguments: ["Anchorage", "Trondheim", "Reykjavik", "Tromso"], [SakinaPrayer.sunrise, .maghrib])
    func theFiveHourNightIsDiyanets(city: String, prayer: SakinaPrayer) throws {
        for row in try minutesFromOfficial(prayer, in: timetable(city), Self.automatic)
        where ["2027-06-11", "2027-06-21"].contains(row.date) {
            #expect(abs(row.minutes) <= 1, "\(city) \(row.date) \(row.minutes)")
        }
    }

    @Test(arguments: [43.5, -47.5, -54.8])
    func automaticIsUnchangedWhereDiyanetHasNoEstimate(latitude: Double) {
        for month in 1...12 {
            for day in [1, 11, 21] {
                let location = place(latitude: latitude)
                #expect(times(month, day, at: location, Self.automatic) == times(month, day, at: location))
            }
        }
    }

    @Test func aChosenMethodTakesDiyanetsTimeOnlyWithoutItsOwnAngle() throws {
        let paris = try timetable("Paris").location
        let egypt = PrayerSettings(preset: .egypt)
        let without = times(6, 4, at: paris, egypt)
        #expect(without[.fajr] == times(6, 4, at: paris, Self.automatic)[.fajr])
        #expect(times(6, 4, at: paris)[.fajr] != times(6, 4, at: paris, Self.automatic)[.fajr])
        let shifted = PrayerSettings(preset: .egypt, offsetsMinutes: [.fajr: -3])
        #expect(times(6, 4, at: paris, shifted)[.fajr] == without[.fajr]?.addingTimeInterval(-180))
    }

    private struct Edge: CustomTestStringConvertible {
        let city: String
        let prayer: SakinaPrayer
        let day: (Int, Int)
        let clock: String
        let estimated: (Int, Int)

        var testDescription: String { "\(city) \(prayer) \(day)" }
    }

    private static let places: [String: PrayerLocation] = [
        "Paris": place("Paris", 48.8566, 2.3522, "Europe/Paris"),
        "London": place("London", 51.5074, -0.1278, "Europe/London"),
        "Berlin": place("Berlin", 52.52, 13.405, "Europe/Berlin"),
        "Oslo": place("Oslo", 59.9139, 10.7522, "Europe/Oslo"),
        "Vancouver": place("Vancouver", 49.2827, -123.1207, "America/Vancouver"),
        "Ushuaia": place("Ushuaia", -54.8019, -68.303, "America/Argentina/Ushuaia"),
        "Anchorage": place("Anchorage", 61.2181, -149.9003, "America/Anchorage"),
    ]

    private static func place(_ name: String, _ latitude: Double, _ longitude: Double, _ zone: String) -> PrayerLocation {
        PrayerLocation(latitude: latitude, longitude: longitude, timeZoneID: zone, countryCode: nil, displayName: name)
    }

    private static let edges: [Edge] = [
        Edge(city: "Paris", prayer: .fajr, day: (6, 12), clock: "06-12 01:58", estimated: (6, 13)),
        Edge(city: "Paris", prayer: .fajr, day: (7, 1), clock: "07-01 01:59", estimated: (6, 30)),
        Edge(city: "London", prayer: .fajr, day: (5, 22), clock: "05-22 01:21", estimated: (5, 23)),
        Edge(city: "London", prayer: .fajr, day: (7, 22), clock: "07-22 01:27", estimated: (7, 21)),
        Edge(city: "London", prayer: .isha, day: (5, 27), clock: "05-28 00:39", estimated: (5, 28)),
        Edge(city: "London", prayer: .isha, day: (7, 15), clock: "07-16 00:52", estimated: (7, 14)),
        Edge(city: "Berlin", prayer: .isha, day: (7, 21), clock: "07-22 00:54", estimated: (7, 20)),
        Edge(city: "Oslo", prayer: .fajr, day: (4, 22), clock: "04-22 01:28", estimated: (4, 23)),
        Edge(city: "Oslo", prayer: .fajr, day: (8, 22), clock: "08-22 01:43", estimated: (8, 21)),
        Edge(city: "Oslo", prayer: .isha, day: (4, 24), clock: "04-25 01:01", estimated: (4, 25)),
        Edge(city: "Oslo", prayer: .isha, day: (8, 18), clock: "08-19 00:56", estimated: (8, 17)),
        Edge(city: "Vancouver", prayer: .fajr, day: (6, 6), clock: "06-06 01:25", estimated: (6, 7)),
        Edge(city: "Vancouver", prayer: .fajr, day: (7, 6), clock: "07-06 01:25", estimated: (7, 5)),
        Edge(city: "Ushuaia", prayer: .fajr, day: (2, 1), clock: "02-01 01:56", estimated: (1, 31)),
        Edge(city: "Ushuaia", prayer: .isha, day: (11, 13), clock: "11-14 01:05", estimated: (11, 14)),
        Edge(city: "Anchorage", prayer: .fajr, day: (4, 17), clock: "04-17 02:32", estimated: (4, 18)),
        Edge(city: "Anchorage", prayer: .fajr, day: (8, 25), clock: "08-25 02:11", estimated: (8, 24)),
        Edge(city: "Anchorage", prayer: .isha, day: (8, 21), clock: "08-22 02:02", estimated: (8, 20)),
    ]

    @Test(arguments: edges)
    private func aChosenMethodUsesItsAngleUpToTheLastDayItIsReached(edge: Edge) throws {
        let location = try #require(Self.places[edge.city])
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: location.timeZoneID)
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let expected = try #require(formatter.date(from: "2027-\(edge.clock)"))
        let ours = try #require(times(edge.day.0, edge.day.1, at: location)[edge.prayer])
        #expect(abs(ours.timeIntervalSince(expected)) <= 180, "\(formatter.string(from: ours))")

        let estimated = times(edge.estimated.0, edge.estimated.1, at: location)
        guard location.latitude < 0 else {
            let diyanet = times(edge.estimated.0, edge.estimated.1, at: location, Self.automatic)
            #expect(estimated[edge.prayer] == diyanet[edge.prayer])
            return
        }
        let sunrise = try #require(estimated[.sunrise])
        let maghrib = try #require(estimated[.maghrib])
        let night = 86400 - maghrib.timeIntervalSince(sunrise)
        let share = edge.prayer == .fajr
            ? sunrise.timeIntervalSince(try #require(estimated[.fajr])) / night
            : try #require(estimated[.isha]).timeIntervalSince(maghrib) / night
        #expect(abs(share - (edge.prayer == .fajr ? 18.0 : 17.0) / 60) < 0.03)
    }

    private func place(latitude: Double) -> PrayerLocation {
        PrayerLocation(
            latitude: latitude, longitude: 11.582,
            timeZoneID: "Europe/Berlin", countryCode: "DE", displayName: "Line"
        )
    }

    @Test(arguments: [PrayerSettings(), automatic, diyanet])
    func timesDoNotJumpAtLatitude48(settings: PrayerSettings) throws {
        for month in 1...12 {
            let south = times(month, 21, at: place(latitude: 47.99), settings)
            let north = times(month, 21, at: place(latitude: 48.01), settings)
            for prayer in SakinaPrayer.allCases {
                let gap = try #require(north[prayer]).timeIntervalSince(#require(south[prayer]))
                #expect(abs(gap) <= 120, "\(month) \(prayer)")
            }
        }
    }

    @Test(arguments: [44.6, 47.5, 48.8, 51.5, 55, 59.9, 61.5, 64, -54.8])
    func prayersStayInOrderAllYear(latitude: Double) throws {
        let utc = try calendar("UTC")
        let start = try #require(utc.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        for settings in PrayerMethodPreset.allCases.map({ PrayerSettings(preset: $0) }) + [Self.automatic] {
            let preset = settings.preset
            var previousIsha: Date?
            for offset in 0..<365 {
                let date = utc.dateComponents(
                    [.month, .day], from: try #require(utc.date(byAdding: .day, value: offset, to: start))
                )
                let today = times(
                    try #require(date.month), try #require(date.day), at: place(latitude: latitude), settings
                )
                let ordered = try SakinaPrayer.allCases.map { try #require(today[$0]) }
                #expect(zip(ordered, ordered.dropFirst()).allSatisfy { $0 < $1 }, "\(preset) \(date)")
                if let previousIsha, preset != .saudi, preset != .qatar {
                    #expect(previousIsha <= ordered[0], "\(preset) \(date)")
                }
                previousIsha = ordered[5]
            }
        }
    }

    @Test(arguments: [automatic, diyanet])
    func thePolarDayAndNightHaveDiyanetsTimes(settings: PrayerSettings) throws {
        let tromso = try timetable("Tromso").location
        for (month, day) in [(6, 21), (12, 21)] {
            let today = times(month, day, at: tromso, settings)
            let ordered = try SakinaPrayer.allCases.map { try #require(today[$0]) }
            #expect(zip(ordered, ordered.dropFirst()).allSatisfy { $0 <= $1 }, "\(month)")
        }
        for prayer in SakinaPrayer.allCases {
            for row in try minutesFromOfficial(prayer, in: timetable("Tromso"), settings)
            where ["2027-06-21", "2027-12-21"].contains(row.date) {
                #expect(abs(row.minutes) <= 2, "\(prayer) \(row.date) \(row.minutes)")
            }
        }
    }

    @Test func ishaAfterMidnightStillBelongsToTheEndingDay() throws {
        let paris = try timetable("Paris").location
        let scheduler = PrayerScheduler(location: paris, settings: PrayerSettings())
        let clock = WorshipClock(scheduler: scheduler, timeZone: try #require(TimeZone(identifier: paris.timeZoneID)))
        let isha = try #require(times(6, 21, at: paris)[.isha])
        let midnight = try #require(try calendar(paris.timeZoneID).date(
            from: DateComponents(year: 2027, month: 6, day: 22)
        ))
        #expect(isha > midnight)
        #expect(scheduler.next(after: midnight) == PrayerEvent(prayer: .isha, time: isha))
        #expect(clock.day(at: midnight).id == "2027-06-21")
        #expect(!clock.openPrayers(at: midnight).contains(.isha))
        #expect(clock.openPrayers(at: isha).contains(.isha))
    }
}
