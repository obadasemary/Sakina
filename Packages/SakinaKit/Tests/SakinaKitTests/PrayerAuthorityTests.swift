import Foundation
@testable import SakinaKit
import Testing

struct PrayerAuthorityTests {
    private struct Timetable: Decodable {
        let city: String
        let country: String
        let lat: Double
        let lon: Double
        let tz: String
        let rows: [String]

        var location: PrayerLocation {
            PrayerLocation(latitude: lat, longitude: lon, timeZoneID: tz, countryCode: country, displayName: city)
        }
    }

    private static let automatic = PrayerSettings(isAutomatic: true)
    private static let listed = [
        "Berlin", "Cologne", "Aachen", "Kassel", "Copenhagen", "Aarhus", "Vienna", "Graz",
        "Stockholm", "Malmö", "Örebro", "Västerås", "Amsterdam", "Rotterdam", "Groningen", "Brussels",
    ]

    private static func place(
        _ name: String, _ latitude: Double, _ longitude: Double, _ zone: String, _ country: String?
    ) -> PrayerLocation {
        PrayerLocation(
            latitude: latitude, longitude: longitude, timeZoneID: zone, countryCode: country, displayName: name
        )
    }

    private static let brussels = place("Brussels", 50.8503, 4.3517, "Europe/Brussels", "BE")
    private static let rotterdam = place("Rotterdam", 51.9225, 4.479, "Europe/Amsterdam", "NL")
    private static let berlin = place("Berlin", 52.52, 13.405, "Europe/Berlin", "DE")

    private func timetable(_ city: String) throws -> Timetable {
        let url = try #require(Bundle.module.url(
            forResource: "authority-samples", withExtension: "json", subdirectory: "Fixtures"
        ))
        let all = try JSONDecoder().decode([Timetable].self, from: Data(contentsOf: url))
        return try #require(all.first { $0.city == city })
    }

    private func times(
        _ year: Int, _ month: Int, _ day: Int, at location: PrayerLocation,
        _ settings: PrayerSettings = automatic
    ) -> [SakinaPrayer: Date] {
        PrayerCalculator.times(
            on: DateComponents(year: year, month: month, day: day), at: location, settings: settings
        ).times
    }

    private func clock(_ time: Date?, _ timeZoneID: String) throws -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: timeZoneID)
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: try #require(time))
    }

    private func forEachDifference(
        in table: Timetable, _ body: (SakinaPrayer, String, Double) -> Void
    ) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: table.tz))
        for row in table.rows {
            let columns = row.split(separator: " ").map(String.init)
            let date = columns[0].split(separator: "-").compactMap { Int($0) }
            try #require(columns.count == 7 && date.count == 3)
            let ours = times(date[0], date[1], date[2], at: table.location)
            for (index, prayer) in SakinaPrayer.allCases.enumerated() {
                let clock = columns[index + 1].split(separator: ":").compactMap { Int($0) }
                let official = try #require(calendar.date(from: DateComponents(
                    year: date[0], month: date[1], day: date[2], hour: clock[0], minute: clock[1]
                )))
                let minutes = try #require(ours[prayer]).timeIntervalSince(official) / 60
                body(prayer, columns[0], remainder(minutes, 1440))
            }
        }
    }

    @Test(arguments: listed)
    func automaticFollowsTheAuthorityOfTheCountry(city: String) throws {
        let table = try timetable(city)
        #expect(table.rows.count >= 20)
        try forEachDifference(in: table) { prayer, date, minutes in
            let allowed: ClosedRange<Double> = switch prayer {
            case .fajr: -2...1
            case .maghrib: 0...1
            case .isha: city == "Brussels" ? -2...2 : -1...2
            default: -1...1
            }
            #expect(allowed.contains(minutes), "\(city) \(date) \(prayer) \(minutes)")
        }
    }

    @Test func fajrIsNotLateInATownWithoutItsOwnPoint() throws {
        try forEachDifference(in: timetable("Duisburg")) { prayer, date, minutes in
            switch prayer {
            case .fajr: #expect((-2...1).contains(minutes), "\(date) \(minutes)")
            case .isha: #expect((-1...2).contains(minutes), "\(date) \(minutes)")
            case .maghrib: #expect((0...1).contains(minutes), "\(date) \(minutes)")
            default: #expect(abs(minutes) <= 1, "\(date) \(prayer) \(minutes)")
            }
        }
    }

    @Test func aTownWithin15KilometersIsNeverLaterThanItsCity() throws {
        let dortmund = Self.place("Dortmund", 51.5136, 7.4653, "Europe/Berlin", "DE")
        let lunen = Self.place("Lünen", 51.6163, 7.5287, "Europe/Berlin", "DE")
        for month in 4...8 {
            for day in [1, 11, 21] {
                let (city, town) = (times(2027, month, day, at: dortmund), times(2027, month, day, at: lunen))
                #expect(try #require(town[.fajr]) <= #require(city[.fajr]), "\(month)-\(day)")
                #expect(try #require(town[.isha]) >= #require(city[.isha]), "\(month)-\(day)")
            }
        }
    }

    @Test func maghribIsNotEarlyInASuburbWithItsOwnTable() throws {
        try forEachDifference(in: timetable("Leonding")) { prayer, date, minutes in
            guard prayer == .maghrib else { return }
            #expect((0...1).contains(minutes), "\(date) \(minutes)")
        }
    }

    @Test(arguments: ["Eschweiler", "Gelsenkirchen", "Oberhausen", "Ratingen", "Offenbach", "Hürth", "Landskrona"])
    func fajrIsNeverLateInTownsBesideAListedCity(town: String) throws {
        try forEachDifference(in: timetable(town)) { prayer, date, minutes in
            let allowed: ClosedRange<Double> = switch prayer {
            case .fajr: -7...1
            case .maghrib: 0...2
            case .isha: -1...7
            default: -1...1
            }
            #expect(allowed.contains(minutes), "\(town) \(date) \(prayer) \(minutes)")
        }
    }

    @Test func aCityLendsItsTableOnlyToItself() throws {
        func north(_ kilometers: Double) -> [SakinaPrayer: Date] {
            times(2027, 6, 21, at: Self.place(
                "Örebro", 59.2753 + kilometers / 111.2, 15.2134, "Europe/Stockholm", "SE"
            ))
        }
        let city = north(0)
        #expect(north(4.5)[.fajr] == city[.fajr])
        #expect(north(4.5)[.isha] == city[.isha])
        for kilometers in [-14.5, -12, -8, -5.5, 5.5, 8, 11, 14.5] {
            #expect(try #require(north(kilometers)[.fajr]) <= #require(city[.fajr]), "\(kilometers)")
            #expect(try #require(north(kilometers)[.isha]) >= #require(city[.isha]), "\(kilometers)")
        }
    }

    private static let borders: [(PrayerLocation, PrayerAuthority?)] = [
        (place("Aachen", 50.7753, 6.0839, "Europe/Berlin", "DE"), .germany),
        (place("Vaals", 50.7705, 6.0181, "Europe/Amsterdam", "NL"), .netherlands),
        (place("Kelmis", 50.7114, 6.0106, "Europe/Brussels", "BE"), .belgium),
        (place("Lille", 50.6292, 3.0573, "Europe/Paris", "FR"), nil),
        (place("Tournai", 50.6056, 3.3878, "Europe/Brussels", "BE"), .belgium),
        (place("Strasbourg", 48.5734, 7.7521, "Europe/Paris", "FR"), nil),
        (place("Kehl", 48.5733, 7.8090, "Europe/Berlin", "de"), .germany),
        (place("Malmö", 55.605, 13.0038, "Europe/Stockholm", "SE"), .sweden),
        (place("Copenhagen", 55.6761, 12.5683, "Europe/Copenhagen", "DK"), .denmark),
        (place("Salzburg", 47.8095, 13.055, "Europe/Vienna", "AT"), .austria),
        (place("Basel", 47.5596, 7.5886, "Europe/Zurich", "CH"), nil),
        (place("Halden", 59.1226, 11.3875, "Europe/Oslo", "NO"), nil),
        (place("Luxembourg", 49.6116, 6.1319, "Europe/Luxembourg", "LU"), nil),
        (place("Dublin", 53.3498, -6.2603, "Europe/Dublin", "IE"), nil),
        (place("Helsinki", 60.1699, 24.9384, "Europe/Helsinki", "FI"), nil),
        (place("Birmingham", 52.4862, -1.8904, "Europe/London", "GB"), nil),
        (place("London", 51.5073, -0.1276, "Europe/London", "GB"), .london),
        (place("Kralendijk", 12.1443, -68.2655, "America/Kralendijk", "NL"), nil),
        (place("Nuuk", 64.1814, -51.6941, "America/Nuuk", "DK"), nil),
        (place("Nowhere", 52.52, 13.405, "Europe/Berlin", nil), nil),
    ]

    @Test func authoritiesStopAtTheirBorders() {
        for (location, authority) in Self.borders {
            #expect(PrayerAuthority.followed(at: location, settings: Self.automatic) == authority, "\(location.displayName)")
            #expect(PrayerAuthority.followed(at: location, settings: PrayerSettings()) == nil)
        }
    }

    @Test func placesWithoutAnAuthorityAndChosenMethodsKeepTheirOwnTimes() {
        for (location, authority) in Self.borders where authority == nil {
            #expect(times(2027, 6, 21, at: location) == times(2027, 6, 21, at: location, PrayerSettings()))
        }
        #expect(times(2027, 6, 21, at: Self.berlin) != times(2027, 6, 21, at: Self.berlin, PrayerSettings()))
    }

    @Test func neighboursAcrossABorderFollowTheirOwnCountry() {
        let aachen = Self.borders[0].0
        let vaals = Self.borders[1].0
        #expect(times(2027, 6, 21, at: aachen)[.fajr] != times(2027, 6, 21, at: vaals)[.fajr])
    }

    @Test func dutchFajrAndIshaStopAtTheAgreedHours() throws {
        let june = times(2027, 6, 21, at: Self.rotterdam)
        #expect(try clock(june[.fajr], "Europe/Amsterdam") == "03:30")
        #expect(try clock(june[.isha], "Europe/Amsterdam") == "23:30")
    }

    @Test(arguments: [
        ("Ghent", 51.0543, 3.7174, 3), ("Liège", 50.6326, 5.5797, -5), ("Ostend", 51.2154, 2.9287, 6),
        ("Genk", 50.965, 5.5001, -4), ("Bruges", 51.2093, 3.2247, 5), ("Namur", 50.4674, 4.8720, -2),
        ("Kortrijk", 50.8280, 3.2649, 5), ("Lokeren", 51.1036, 3.9936, 2), ("Verviers", 50.5891, 5.8628, -6),
        ("Antwerp", 51.2194, 4.4025, 0), ("Charleroi", 50.4108, 4.4446, 0),
    ])
    func belgianTownsAddTheirPublishedMinutes(town: String, latitude: Double, longitude: Double, minutes: Int) {
        let location = Self.place(town, latitude, longitude, "Europe/Brussels", "BE")
        let expected = times(2027, 6, 21, at: Self.brussels).mapValues { $0.addingTimeInterval(Double(minutes) * 60) }
        #expect(times(2027, 6, 21, at: location) == expected)
    }

    @Test func theLeapDayHasTimesInBelgium() throws {
        let leap = try #require(times(2028, 2, 29, at: Self.brussels)[.fajr])
        let next = try #require(times(2028, 3, 1, at: Self.brussels)[.fajr])
        #expect(abs(next.timeIntervalSince(leap) - 86400) <= 180)
    }

    @Test(arguments: [berlin, brussels, rotterdam])
    func theUsersMinutesAndHanafiAsrApply(location: PrayerLocation) throws {
        let plain = times(2027, 3, 1, at: location)
        let changed = times(2027, 3, 1, at: location, PrayerSettings(
            hanafiAsr: true, offsetsMinutes: [.fajr: -3, .isha: 5], isAutomatic: true
        ))
        #expect(changed[.fajr] == plain[.fajr]?.addingTimeInterval(-180))
        #expect(changed[.isha] == plain[.isha]?.addingTimeInterval(300))
        #expect(changed[.maghrib] == plain[.maghrib])
        #expect(try #require(changed[.asr]).timeIntervalSince(#require(plain[.asr])) > 1800)
    }

    @Test(arguments: [brussels, rotterdam, place("Groningen", 53.219, 6.567, "Europe/Amsterdam", "NL")])
    func prayersStayInOrderAllYearInTheLowCountries(location: PrayerLocation) throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let start = try #require(utc.date(from: DateComponents(year: 2028, month: 1, day: 1)))
        var previousIsha: Date?
        for offset in 0..<366 {
            let day = utc.dateComponents(
                [.year, .month, .day], from: try #require(utc.date(byAdding: .day, value: offset, to: start))
            )
            let today = PrayerCalculator.times(on: day, at: location, settings: Self.automatic).times
            let ordered = try SakinaPrayer.allCases.map { try #require(today[$0]) }
            #expect(zip(ordered, ordered.dropFirst()).allSatisfy { $0 < $1 }, "\(day)")
            if let previousIsha { #expect(previousIsha < ordered[0], "\(day)") }
            previousIsha = ordered[5]
        }
    }
}
