public enum PrayerAuthority: CaseIterable, Equatable, Sendable {
    case london, germany, sweden, denmark, austria, netherlands, belgium

    private static let mainlandLatitudes = 46.0...70.0
    private static let mainlandLongitudes = 2.0...25.0

    public static func followed(at location: PrayerLocation, settings: PrayerSettings) -> PrayerAuthority? {
        guard settings.isAutomatic else { return nil }
        if LondonTimetable.covers(location) { return .london }
        guard
            mainlandLatitudes.contains(location.latitude),
            mainlandLongitudes.contains(location.longitude)
        else { return nil }
        return switch location.countryCode?.uppercased() {
        case "DE": .germany
        case "SE": .sweden
        case "DK": .denmark
        case "AT": .austria
        case "NL": .netherlands
        case "BE": .belgium
        default: nil
        }
    }

    public var usesDiyanetRule: Bool {
        switch self {
        case .germany, .sweden, .denmark, .austria: true
        case .london, .netherlands, .belgium: false
        }
    }
}
