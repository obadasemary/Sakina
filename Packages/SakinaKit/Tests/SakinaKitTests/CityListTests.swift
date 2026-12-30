import Foundation
@testable import SakinaKit
import Testing

struct CityListTests {
    private struct City: Decodable {
        let name_en: String
        let name_ar: String
        let country: String
        let lat: Double
        let lon: Double
        let tz: String

        var location: PrayerLocation {
            PrayerLocation(latitude: lat, longitude: lon, timeZoneID: tz, countryCode: country, displayName: name_en)
        }
    }

    private static let automatic = PrayerSettings(isAutomatic: true)
    private static let expected: [String: (authority: PrayerAuthority, zone: String)] = [
        "GB": (.london, "Europe/London"), "DE": (.germany, "Europe/Berlin"), "SE": (.sweden, "Europe/Stockholm"),
        "DK": (.denmark, "Europe/Copenhagen"), "AT": (.austria, "Europe/Vienna"),
        "NL": (.netherlands, "Europe/Amsterdam"), "BE": (.belgium, "Europe/Brussels"),
    ]

    private func cities() throws -> [City] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let url = root.appendingPathComponent("boringNotch/Sakina/Resources/cities.json")
        return try JSONDecoder().decode([City].self, from: Data(contentsOf: url))
    }

    @Test func everyListedCityFollowsItsOwnAuthority() throws {
        let cities = try cities()
        #expect(Set(cities.map { "\($0.country)/\($0.name_en)" }).count == cities.count)
        for city in cities {
            let expected = Self.expected[city.country]
            let followed = PrayerAuthority.followed(at: city.location, settings: Self.automatic)
            #expect(followed == expected?.authority, "\(city.name_en)")
            #expect(expected == nil || expected?.zone == city.tz, "\(city.name_en)")
            #expect(TimeZone(identifier: city.tz) != nil, "\(city.name_en)")
            #expect(city.name_ar.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }, "\(city.name_en)")
        }
        #expect(Set(cities.map(\.country)).isSuperset(of: Self.expected.keys))
    }

    @Test func everyCityUnderDiyanetsRuleHasAPointAtItsListedPlace() throws {
        for city in try cities() where Self.expected[city.country]?.authority.usesDiyanetRule == true {
            let towns = try #require(DiyanetPoint.towns[city.country])
            #expect(towns.contains { $0.city == (city.lat, city.lon) }, "\(city.name_en)")
        }
    }

    @Test func theMainCitiesOfEachAuthorityAreListed() throws {
        let names = Set(try cities().map { "\($0.country)/\($0.name_en)" })
        for city in [
            "GB/London", "DE/Berlin", "DE/Hamburg", "DE/Munich", "DE/Cologne", "DE/Aachen", "SE/Stockholm", "SE/Malmö",
            "DK/Copenhagen", "AT/Vienna", "NL/Amsterdam", "NL/Rotterdam", "BE/Brussels", "BE/Antwerp",
        ] {
            #expect(names.contains(city), "\(city)")
        }
    }

    @Test(arguments: [
        (50.6292, 3.0573, "Europe/Paris", nil), (48.5734, 7.7521, "Europe/Paris", nil),
        (50.7753, 6.0839, "Europe/Berlin", "DE"), (55.605, 13.0038, "Europe/Stockholm", "SE"),
        (50.8503, 4.3517, "Europe/Brussels", "BE"), (47.5596, 7.5886, "Europe/Zurich", nil),
    ] as [(Double, Double, String, String?)])
    func aFixWithoutACountryStaysOnItsSideOfTheBorder(
        latitude: Double, longitude: Double, zone: String, country: String?
    ) throws {
        let fix = PrayerLocation(
            latitude: latitude, longitude: longitude, timeZoneID: zone, countryCode: nil, displayName: ""
        )
        #expect(fix.nearest(in: try cities().map(\.location), withinKilometers: 500)?.countryCode == country)
    }
}
