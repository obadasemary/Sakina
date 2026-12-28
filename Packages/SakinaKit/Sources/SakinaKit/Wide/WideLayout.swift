public struct WideLayout: Equatable, Sendable {
    public struct Slot: Equatable, Sendable {
        public let pages: [WideColumn]
        public let width: Double
    }

    public static let spacing: Double = 28
    public static let railWidth: Double = 42

    public let slots: [Slot]

    public init(columns: [WideColumn], width: Double) {
        let groups = Self.groups(of: columns, in: width)
        let rail = (groups.last?.count ?? 0) > 1 ? Self.railWidth : 0
        let gaps = Self.spacing * Double(max(groups.count - 1, 0))
        slots = zip(groups, Self.widths(of: groups, sharing: width - gaps - rail)).map(Slot.init)
    }

    public var lastSlotWidth: Double {
        guard let last = slots.last else { return 0 }
        return last.width + (last.pages.count > 1 ? Self.railWidth : 0)
    }

    public var sideIcons: [WideColumn] {
        guard let pages = slots.last?.pages, pages.count > 1 else { return [] }
        return pages
    }

    public func lastPage(remembered: WideColumn?, showsHistory: Bool = false) -> WideColumn? {
        guard let pages = slots.last?.pages else { return nil }
        if showsHistory, pages.contains(.history) { return .history }
        if let remembered, pages.contains(remembered) { return remembered }
        return pages.first
    }

    private static func groups(of columns: [WideColumn], in width: Double) -> [[WideColumn]] {
        guard !columns.isEmpty else { return [] }
        let minimums = columns.map(\.minimumWidth)
        let gaps = spacing * Double(columns.count - 1)
        if minimums.reduce(gaps, +) <= width { return columns.map { [$0] } }
        let count = (1..<columns.count).reversed().first { count in
            let alone = minimums.prefix(count - 1).reduce(0, +)
            let shared = minimums.dropFirst(count - 1).max() ?? 0
            return alone + shared + spacing * Double(count - 1) + railWidth <= width
        } ?? 1
        return columns.prefix(count - 1).map { [$0] } + [Array(columns.dropFirst(count - 1))]
    }

    private static func widths(of groups: [[WideColumn]], sharing free: Double) -> [Double] {
        let minimums = groups.map { $0.map(\.minimumWidth).max() ?? 0 }
        let weights = groups.map { $0 == [.music] ? 4.0 / 3 : 1 }
        var fixed = groups.indices.map { groups[$0] == [.clock] ? minimums[$0] : nil }
        while true {
            let open = groups.indices.filter { fixed[$0] == nil }
            let remaining = fixed.compactMap { $0 }.reduce(free, -)
            let unit = remaining / open.map { weights[$0] }.reduce(0, +)
            let short = open.filter { unit * weights[$0] < minimums[$0] }
            if short.isEmpty { return groups.indices.map { fixed[$0] ?? unit * weights[$0] } }
            for index in short { fixed[index] = minimums[index] }
        }
    }
}
