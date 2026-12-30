import Foundation
import SakinaKit
import Testing

struct FajrBeforeMidnightTests {
    private let zone: TimeZone
    private let calendar: Calendar
    private let scheduler = PrayerScheduler(
        location: PrayerLocation(
            latitude: 58.6035, longitude: 49.6679,
            timeZoneID: "Europe/Kirov", countryCode: "RU", displayName: "Kirov"
        ),
        settings: PrayerSettings(preset: .muslimWorldLeague)
    )
    private let coming: DayPrayerTimes
    private let fajr: Date
    private let midnight: Date

    init() throws {
        zone = try #require(TimeZone(identifier: "Europe/Kirov"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        self.calendar = calendar
        midnight = try #require(calendar.date(from: DateComponents(year: 2027, month: 4, day: 26)))
        coming = scheduler.times(onDayOf: midnight)
        fajr = try #require(coming.times[.fajr])
        try #require(fajr < midnight && midnight.timeIntervalSince(fajr) < 3600)
    }

    private var clock: WorshipClock { WorshipClock(scheduler: scheduler, timeZone: zone) }

    @Test func theWorshipDayTurnsAtFajr() {
        #expect(clock.day(at: fajr.addingTimeInterval(-1)).id == "2027-04-25")
        #expect(clock.day(at: fajr).id == "2027-04-26")
        #expect(clock.day(at: midnight).id == "2027-04-26")
    }

    @Test func onlyFajrIsOpenOnTheNewDay() {
        #expect(clock.openPrayers(at: fajr) == [.fajr])
        #expect(clock.latestPrayer(at: fajr) == .fajr)
        #expect(clock.openingSet(at: fajr) == .morning)
        #expect(clock.openPrayers(at: fajr.addingTimeInterval(-1)).contains(.isha))
    }

    @Test func theShownTimesAreTheNewDays() {
        #expect(clock.shownTimes(at: fajr) == coming.times)
        #expect(clock.shownTimes(at: midnight) == coming.times)
    }

    @Test func theComingFajrIsShownOnceIshaStarts() throws {
        let ending = scheduler.times(onDayOf: midnight, addingDays: -1)
        let isha = try #require(ending.times[.isha])
        #expect(clock.shownTimes(at: isha.addingTimeInterval(-1)) == ending.times)
        for moment in [isha, fajr.addingTimeInterval(-1)] {
            let shown = try #require(clock.shownTimes(at: moment))
            #expect(shown[.fajr] == fajr)
            #expect(shown[.isha] == isha)
        }
    }

    @Test func fajrIsTheActivePrayerUntilSunrise() throws {
        let sunrise = try #require(coming.times[.sunrise])
        #expect(scheduler.active(at: fajr.addingTimeInterval(-1)) == .isha)
        #expect(scheduler.active(at: fajr) == .fajr)
        #expect(scheduler.active(at: midnight) == .fajr)
        #expect(scheduler.active(at: sunrise.addingTimeInterval(-1)) == .fajr)
        #expect(scheduler.active(at: sunrise) == nil)
    }

    @Test func fajrIsTheCurrentPrayer() {
        #expect(scheduler.current(at: fajr) == PrayerEvent(prayer: .fajr, time: fajr))
    }
}
