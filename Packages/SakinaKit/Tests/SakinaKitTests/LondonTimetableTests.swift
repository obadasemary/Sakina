import Foundation
@testable import SakinaKit
import Testing

struct LondonTimetableTests {
    private struct Sample: Decodable {
        let rows: [String]
    }

    private static let columns: [(prayer: SakinaPrayer, hanafi: Bool)] = [
        (.fajr, false), (.sunrise, false), (.dhuhr, false), (.asr, false), (.asr, true), (.maghrib, false), (.isha, false),
    ]
    private static let whitechapel = place(51.5176, -0.0655)

    private static func place(_ latitude: Double, _ longitude: Double, country: String? = "GB") -> PrayerLocation {
        PrayerLocation(
            latitude: latitude, longitude: longitude,
            timeZoneID: "Europe/London", countryCode: country, displayName: "Place"
        )
    }

    private func times(
        _ year: Int, _ month: Int, _ day: Int, at location: PrayerLocation = whitechapel,
        settings: PrayerSettings = PrayerSettings(isAutomatic: true)
    ) -> [SakinaPrayer: Date] {
        PrayerCalculator.times(
            on: DateComponents(year: year, month: month, day: day), at: location, settings: settings
        ).times
    }

    private func london() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        return calendar
    }

    @Test func automaticFollowsTheUnifiedTimetableInLondon() throws {
        let url = try #require(Bundle.module.url(
            forResource: "london-unified-sample", withExtension: "json", subdirectory: "Fixtures"
        ))
        let rows = try JSONDecoder().decode(Sample.self, from: Data(contentsOf: url)).rows
        #expect(rows.count == 72)
        let calendar = try london()
        for row in rows {
            let fields = row.split(separator: " ")
            let date = fields[0].split(separator: "-").compactMap { Int($0) }
            try #require(fields.count == 8 && date.count == 3)
            for (index, column) in Self.columns.enumerated() {
                let clock = fields[index + 1].split(separator: ":").compactMap { Int($0) }
                let official = try #require(calendar.date(from: DateComponents(
                    year: date[0], month: date[1], day: date[2], hour: clock[0], minute: clock[1]
                )))
                let settings = PrayerSettings(hanafiAsr: column.hanafi, isAutomatic: true)
                let ours = try #require(times(date[0], date[1], date[2], settings: settings)[column.prayer])
                let minutes = ours.timeIntervalSince(official) / 60
                let allowed: ClosedRange<Double> = switch column.prayer {
                case .fajr: -2...1
                case .isha: -1...2
                default: 0...0
                }
                #expect(allowed.contains(minutes), "\(fields[0]) \(column.prayer) \(minutes)")
            }
        }
    }

    @Test(arguments: [(51.6565, -0.3903), (51.3762, -0.0982), (51.5590, 0.2210), (51.4700, -0.4543)])
    func oneTimetableServesAllOfLondon(latitude: Double, longitude: Double) {
        #expect(times(2027, 6, 21, at: Self.place(latitude, longitude)) == times(2027, 6, 21))
    }

    @Test func otherPlacesAndChosenMethodsKeepTheirOwnTimes() {
        let birmingham = Self.place(52.4862, -1.8904)
        #expect(times(2027, 6, 21, at: birmingham) == times(2027, 6, 21, at: birmingham, settings: PrayerSettings()))
        #expect(times(2027, 6, 21, settings: PrayerSettings()) != times(2027, 6, 21))
    }

    @Test func londonIsKnownBeforeItsCountryIs() {
        let unnamed = Self.place(51.5176, -0.0655, country: nil)
        #expect(times(2027, 6, 21, at: unnamed) == times(2027, 6, 21))
    }

    @Test func onlyTheAutomaticMethodInLondonIsNamedAfterItsTimetable() {
        let automatic = PrayerSettings(isAutomatic: true)
        #expect(PrayerAuthority.followed(at: Self.whitechapel, settings: automatic) == .london)
        #expect(PrayerAuthority.followed(at: Self.whitechapel, settings: PrayerSettings()) == nil)
        #expect(PrayerAuthority.followed(at: Self.place(52.4862, -1.8904), settings: automatic) == nil)
    }

    @Test func theUsersMinutesAreAdded() throws {
        let shifted = times(2027, 3, 1, settings: PrayerSettings(
            offsetsMinutes: [.fajr: -3, .maghrib: 2, .isha: 5], isAutomatic: true
        ))
        let plain = times(2027, 3, 1)
        #expect(shifted[.fajr] == plain[.fajr]?.addingTimeInterval(-180))
        #expect(shifted[.sunrise] == plain[.sunrise])
        #expect(shifted[.maghrib] == plain[.maghrib]?.addingTimeInterval(120))
        #expect(shifted[.isha] == plain[.isha]?.addingTimeInterval(300))
    }

    @Test func fajrAndIshaMoveSmoothlyAllYear() throws {
        let calendar = try london()
        let start = try #require(calendar.date(from: DateComponents(year: 2027, month: 12, day: 1)))
        var previous: (fajr: Date, isha: Date)?
        for offset in 0..<400 {
            let day = calendar.dateComponents(
                [.year, .month, .day], from: try #require(calendar.date(byAdding: .day, value: offset, to: start))
            )
            let today = times(try #require(day.year), try #require(day.month), try #require(day.day))
            let fajr = try #require(today[.fajr])
            let isha = try #require(today[.isha])
            if let previous {
                #expect(abs(fajr.timeIntervalSince(previous.fajr) - 86400) <= 300, "\(day)")
                #expect(abs(isha.timeIntervalSince(previous.isha) - 86400) <= 300, "\(day)")
            }
            previous = (fajr, isha)
        }
    }
}
