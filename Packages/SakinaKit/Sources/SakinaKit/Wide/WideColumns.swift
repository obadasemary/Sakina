public struct WideColumns: Codable, Equatable, Sendable {
    private var names: [String: [String]]

    public init() {
        names = [:]
    }

    public init(from decoder: any Decoder) throws {
        names = try decoder.singleValueContainer().decode([String: [String]].self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(names)
    }

    public func chosen(in tab: WideTab) -> [WideColumn] {
        var seen = Set<WideColumn>()
        let saved = (names[tab.rawValue] ?? [])
            .compactMap(WideColumn.init(rawValue:))
            .filter { tab.allows($0) && seen.insert($0).inserted }
        if tab == .home { return saved.isEmpty ? tab.defaultColumns : saved }
        return saved + tab.defaultColumns.filter { !seen.contains($0) }
    }

    public func shown(in tab: WideTab, isAvailable: (WideColumn) -> Bool) -> [WideColumn] {
        let available = chosen(in: tab).filter(isAvailable)
        if tab == .home, available.isEmpty { return tab.defaultColumns.filter(isAvailable) }
        return available
    }

    public var addable: [WideColumn] {
        let chosen = chosen(in: .home)
        return WideColumn.allCases.filter { !chosen.contains($0) }
    }

    public mutating func move(_ column: WideColumn, by places: Int, in tab: WideTab) {
        var order = chosen(in: tab)
        guard let index = order.firstIndex(of: column) else { return }
        let target = index + min(max(places, -index), order.count - 1 - index)
        order.insert(order.remove(at: index), at: target)
        save(order, in: tab)
    }

    public mutating func move(_ column: WideColumn, before other: WideColumn?, in tab: WideTab) {
        var order = chosen(in: tab)
        guard column != other, let index = order.firstIndex(of: column) else { return }
        order.remove(at: index)
        if let other {
            guard let target = order.firstIndex(of: other) else { return }
            order.insert(column, at: target)
        } else {
            order.append(column)
        }
        save(order, in: tab)
    }

    public mutating func move(_ column: WideColumn, to other: WideColumn, in tab: WideTab) {
        let order = chosen(in: tab)
        guard let index = order.firstIndex(of: column), let target = order.firstIndex(of: other) else { return }
        move(column, by: target - index, in: tab)
    }

    public mutating func add(_ column: WideColumn) {
        let order = chosen(in: .home)
        guard !order.contains(column) else { return }
        save(order + [column], in: .home)
    }

    public func canRemove(_ column: WideColumn, isAvailable: (WideColumn) -> Bool = { _ in true }) -> Bool {
        let order = chosen(in: .home)
        guard order.contains(column) else { return false }
        return !isAvailable(column) || order.filter(isAvailable).count > 1
    }

    public mutating func remove(_ column: WideColumn, isAvailable: (WideColumn) -> Bool = { _ in true }) {
        guard canRemove(column, isAvailable: isAvailable) else { return }
        save(chosen(in: .home).filter { $0 != column }, in: .home)
    }

    private mutating func save(_ order: [WideColumn], in tab: WideTab) {
        let old = chosen(in: tab)
        guard order != old else { return }
        let replaced = Set(old.map(\.rawValue))
        let kept = (names[tab.rawValue] ?? []).filter { !replaced.contains($0) }
        names[tab.rawValue] = order.map(\.rawValue) + kept
    }
}

private extension WideTab {
    func allows(_ column: WideColumn) -> Bool {
        self == .home || defaultColumns.contains(column)
    }
}
