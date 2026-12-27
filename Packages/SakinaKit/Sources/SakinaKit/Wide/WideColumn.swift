public enum WideColumn: String, CaseIterable, Codable, Sendable {
    case music, clock, upNext, habitsAndFocus, shelf
    case times, day, adhkar, tasbeeh, quran
    case tasks, focus, habits, history
    case clipboard, system, shortcuts

    public static func today(rememberedPage: String, showsHistory: Bool = false) -> WideColumn {
        showsHistory ? .history : WideColumn(rawValue: rememberedPage) ?? .habits
    }

    public func isAvailable(hasShelf: Bool, hasClock: Bool) -> Bool {
        switch self {
        case .shelf: hasShelf
        case .clock: hasClock
        case .music, .upNext, .habitsAndFocus, .times, .day, .adhkar, .tasbeeh, .quran,
             .tasks, .focus, .habits, .history, .clipboard, .system, .shortcuts: true
        }
    }

    var minimumWidth: Double {
        switch self {
        case .clock: 229
        case .upNext, .habitsAndFocus: 220
        case .music, .shelf, .times, .day, .adhkar, .tasbeeh, .quran,
             .tasks, .focus, .habits, .history, .clipboard, .system, .shortcuts: 340
        }
    }
}

public enum WideTab: String, CaseIterable, Codable, Sendable {
    case home, prayer, today, tools

    public var defaultColumns: [WideColumn] {
        switch self {
        case .home: [.music, .clock, .upNext, .habitsAndFocus]
        case .prayer: [.times, .day, .adhkar, .tasbeeh, .quran]
        case .today: [.tasks, .focus, .habits, .history]
        case .tools: [.clipboard, .system, .shortcuts]
        }
    }
}
