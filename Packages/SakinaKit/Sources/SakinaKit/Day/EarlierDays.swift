public struct EarlierDays: Equatable, Sendable {
    public let shown: WorshipDay
    public let hasNext: Bool
    private let yesterday: WorshipDay

    public init(chosen: WorshipDay?, today: WorshipDay) {
        yesterday = today.adding(-1)
        shown = min(chosen ?? yesterday, yesterday)
        hasNext = shown < yesterday
    }

    public func hasPrevious(firstDay: WorshipDay?) -> Bool {
        firstDay.map { $0 < shown } ?? false
    }

    public func choice(_ day: WorshipDay) -> WorshipDay? {
        day < yesterday ? day : nil
    }
}
