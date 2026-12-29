import Foundation

struct DiyanetYear {
    struct Day {
        let fajr: Double
        let sunrise: Double
        let maghrib: Double
        let isha: Double
        let isNightHeld: Bool
    }

    private enum Side: Int {
        case before = -1
        case after = 1
    }

    private struct Transition {
        let fajr: Double
        let isha: Double
        var fajrDays = 0
        var ishaDays = 0
    }

    private struct Night {
        let sunrise: Double
        let maghrib: Double

        var length: Double { 1440 - (maghrib - sunrise) }
    }

    private struct Sun {
        let declination: Double
        let noon: Double
    }

    private static let lowestLatitude = 44.0
    private static let fajrAngle = 18.0
    private static let ishaAngle = 16.0
    private static let horizonAngle = 50.0 / 60
    private static let horizonMargin = 7.0
    private static let noonMargin = 5.0
    private static let shortestHalf = 150.0
    private static let heldNight = 301.0
    private static let transitionMinutes = 20.0
    private static let longestSearch = 183

    private let latitude: Double
    private let longitude: Double
    private let midsummer: Int
    private var share = 0.0
    private var estimated = 0...0
    private var midsummerNight: Night?
    private var midsummerEstimate: (fajr: Double, isha: Double)?
    private var before = Transition(fajr: 0, isha: 0)
    private var after = Transition(fajr: 0, isha: 0)

    init?(year: Int, latitude: Double, longitude: Double) {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        guard
            latitude >= Self.lowestLatitude,
            let solstice = utc.date(from: DateComponents(year: year, month: 6, day: 21))
        else { return nil }
        self.latitude = latitude.radians
        self.longitude = longitude
        midsummer = Self.index(of: solstice)

        let shortest = night(on: midsummer)
        if shortest.length <= Self.heldNight {
            midsummerNight = shortest
        }

        guard let lastDawn = firstDawn(from: midsummer, by: -1), let dawn = trueFajr(on: lastDawn) else { return nil }
        let evening = night(on: lastDawn)
        share = (dawn + 1440 - evening.maghrib) / 3 / evening.length

        if lastDawn == midsummer {
            if let isha = trueIsha(on: midsummer), isha <= estimate(on: midsummer).isha { return nil }
            estimated = midsummer...midsummer
        } else {
            guard let nextDawn = firstDawn(from: midsummer + 1, by: 1) else { return nil }
            estimated = (lastDawn + 1)...(nextDawn - 1)
        }
        if midsummerNight != nil {
            midsummerEstimate = estimate(on: midsummer)
        }
        before = transition(.before)
        after = transition(.after)
    }

    static func index(of midnightUTC: Date) -> Int {
        Int((midnightUTC.timeIntervalSince1970 / 86400).rounded())
    }

    func day(_ day: Int) -> Day? {
        let night = night(on: day)
        let sun = sun(on: day)
        let horizon = minutesFromNoon(toAngle: Self.horizonAngle, sun)
        let isNightHeld = horizon.map {
            night.sunrise > sun.noon - $0 - Self.horizonMargin || night.maghrib < sun.noon + $0 + Self.horizonMargin
        } ?? (sun.declination > 0)

        let fajr: Double?
        let isha: Double?
        if estimated.contains(day) {
            (fajr, isha) = estimate(on: day)
        } else {
            let side = day < estimated.lowerBound ? before : after
            let distance = day < estimated.lowerBound ? estimated.lowerBound - day : day - estimated.upperBound
            fajr = distance <= side.fajrDays
                ? side.fajr + Self.transitionMinutes * Double(distance) / Double(side.fajrDays)
                : trueFajr(on: day)
            isha = distance <= side.ishaDays
                ? side.isha - Self.transitionMinutes * Double(distance) / Double(side.ishaDays)
                : trueIsha(on: day)
        }
        guard let fajr, let isha else { return nil }
        return Day(
            fajr: fajr, sunrise: night.sunrise, maghrib: night.maghrib, isha: isha, isNightHeld: isNightHeld
        )
    }

    private func firstDawn(from start: Int, by step: Int) -> Int? {
        stride(from: start, to: start + step * Self.longestSearch, by: step).first { trueFajr(on: $0) != nil }
    }

    private func transition(_ side: Side) -> Transition {
        let edge = side == .before ? estimated.lowerBound : estimated.upperBound
        let target = estimate(on: edge)

        func days(to target: Double, _ time: (Int) -> Double?) -> Int {
            var last = 0
            for distance in 1..<Self.longestSearch {
                if let time = time(edge + side.rawValue * distance), abs(time - target) <= Self.transitionMinutes {
                    last = distance
                } else if last > 0 {
                    break
                }
            }
            return last
        }

        return Transition(
            fajr: target.fajr,
            isha: target.isha,
            fajrDays: days(to: target.fajr, trueFajr),
            ishaDays: days(to: target.isha, trueIsha)
        )
    }

    private func estimate(on day: Int) -> (fajr: Double, isha: Double) {
        let night = night(on: day)
        let isha = night.maghrib + share * night.length
        let fajr = night.sunrise - share * night.length * Self.fajrAngle / Self.ishaAngle
        guard let midsummerEstimate else { return (fajr, isha) }
        return (max(fajr, midsummerEstimate.fajr), min(isha, midsummerEstimate.isha))
    }

    private func night(on day: Int) -> Night {
        let sun = sun(on: day)
        let dhuhr = sun.noon + Self.noonMargin
        let horizon = minutesFromNoon(toAngle: Self.horizonAngle, sun) ?? (sun.declination > 0 ? 720 : 0)
        let sunrise = min(sun.noon - horizon - Self.horizonMargin, dhuhr - Self.shortestHalf)
        let maghrib = max(sun.noon + horizon + Self.horizonMargin, dhuhr + Self.shortestHalf)
        let held = Night(
            sunrise: max(sunrise, dhuhr - 720 + Self.shortestHalf),
            maghrib: min(maghrib, dhuhr + 720 - Self.shortestHalf)
        )
        guard let midsummerNight else { return held }
        return Night(
            sunrise: max(held.sunrise, midsummerNight.sunrise),
            maghrib: min(held.maghrib, midsummerNight.maghrib)
        )
    }

    private func trueFajr(on day: Int) -> Double? {
        let sun = sun(on: day)
        return minutesFromNoon(toAngle: Self.fajrAngle, sun).map { sun.noon - $0 }
    }

    private func trueIsha(on day: Int) -> Double? {
        let sun = sun(on: day)
        return minutesFromNoon(toAngle: Self.ishaAngle, sun).map { sun.noon + $0 }
    }

    private func sun(on day: Int) -> Sun {
        let position = SolarPosition(at: Date(timeIntervalSince1970: Double(day) * 86400))
        return Sun(declination: position.declination, noon: 720 - 4 * longitude - position.equationOfTime)
    }

    private func minutesFromNoon(toAngle angle: Double, _ sun: Sun) -> Double? {
        let cosine = (-sin(angle.radians) - sin(latitude) * sin(sun.declination))
            / (cos(latitude) * cos(sun.declination))
        guard abs(cosine) <= 1 else { return nil }
        return 4 * acos(cosine).degrees
    }
}
