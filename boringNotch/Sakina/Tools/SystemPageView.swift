import SakinaKit
import SwiftUI

struct SystemPageView: View {
    @Environment(\.isNarrowPage) private var isNarrow
    @State private var id = UUID()

    private var monitor: SystemMonitor { .shared }
    private var text: PrayerTimeText { PlannerServices.shared.timeText }

    var body: some View {
        ZStack {
            if isNarrow {
                LazyVGrid(columns: Array(repeating: GridItem(spacing: 7), count: 2), spacing: 7) { tiles }
            } else {
                HStack(spacing: 7) { tiles }
            }
        }
        .onAppear { monitor.start(for: id) }
        .onDisappear { monitor.stop(for: id) }
    }

    @ViewBuilder
    private var tiles: some View {
        cpu
        memory
        network
        if let battery = monitor.battery {
            self.battery(battery)
        }
    }

    private var cpu: some View {
        SystemTile(title: "CPU") {
            if let cpu = monitor.cpu {
                percent(Int((cpu * 100).rounded()))
            } else {
                BigNumber.missing
            }
        } content: {
            Spacer(minLength: 0)
            Sparkline(values: monitor.points.map(\.cpu), top: 1)
        }
    }

    private var memory: some View {
        SystemTile(title: "Memory") {
            if let memory = monitor.memory {
                let used = text.gigabytes(memory.used)
                let total = text.memorySize(memory.total)
                BigNumber(number: used, in: String(localized: "\(used) of \(total)", locale: text.locale))
            } else {
                BigNumber.missing
            }
        } content: {
            Spacer(minLength: 0)
            if let memory = monitor.memory {
                LevelBar(level: Double(memory.used) / Double(memory.total), color: memory.pressure.color)
                TileCaption(text: memory.pressure.title)
            }
        }
    }

    private var network: some View {
        SystemTile(title: "Network") {
            NetworkRate(icon: "arrow.down", rate: monitor.network.map { text.rate($0.down) }) {
                String(localized: "Down \($0)", locale: text.locale)
            }
            .foregroundStyle(.look(.ink))
        } content: {
            if isNarrow {
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    networkLine
                        .frame(minWidth: 24)
                    upRate
                        .layoutPriority(1)
                }
            } else {
                upRate
                Spacer(minLength: 0)
                networkLine
            }
        }
    }

    private var upRate: some View {
        NetworkRate(icon: "arrow.up", rate: monitor.network.map { text.rate($0.up) }) {
            String(localized: "Up \($0)", locale: text.locale)
        }
        .foregroundStyle(.look(.secondary))
    }

    private var networkLine: some View {
        Sparkline(values: monitor.points.map(\.down), top: Self.quietNetwork)
    }

    private func battery(_ battery: BatteryUse) -> some View {
        SystemTile(title: "tools.battery") {
            percent(battery.percent)
        } content: {
            Spacer(minLength: 0)
            LevelBar(level: Double(battery.percent) / 100, color: .visible(.sakinaGreen))
            TileCaption(text: caption(of: battery))
        }
    }

    private func percent(_ value: Int) -> BigNumber {
        BigNumber(number: text.number(value), in: text.percent(value))
    }

    private func caption(of battery: BatteryUse) -> String {
        let source = battery.isPluggedIn ? String(localized: "Plugged in") : String(localized: "On battery")
        guard let cycles = battery.cycles else { return source }
        return String(localized: "\(text.cycles(cycles)) · \(source)", locale: text.locale)
    }

    private static let quietNetwork = 100_000.0
}

private struct SystemTile<Number: View, Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let number: Number
    @ViewBuilder let content: Content

    @Environment(\.isNarrowPage) private var isNarrow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isNarrow {
                HStack(spacing: 0) {
                    name
                        .fixedSize()
                    Spacer(minLength: 5)
                    number
                }
            } else {
                name
                number
            }
            content
        }
        .lineLimit(1)
        .padding(.horizontal, isNarrow ? 10 : 11)
        .padding(.vertical, isNarrow ? 6 : 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: isNarrow ? 62 : 104)
        .lookSurface(.card, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Text(title)
            .font(.system(size: 11))
            .foregroundStyle(.look(.secondary))
    }
}

private struct BigNumber: View {
    static let missing = BigNumber(number: "–", in: "–")

    private let number: String
    private let sentence: String

    @Environment(\.look) private var look

    init(number: String, in sentence: String) {
        self.number = number
        self.sentence = sentence
    }

    var body: some View {
        Text(text)
            .minimumScaleFactor(0.7)
    }

    private var text: AttributedString {
        var text = AttributedString(sentence)
        text.font = .system(size: 11)
        text.foregroundColor = look.color(.secondary)
        if let range = text.range(of: number) {
            text[range].font = .system(size: 21, weight: .semibold).monospacedDigit()
            text[range].foregroundColor = look.color(.ink)
        }
        return text
    }
}

private struct NetworkRate: View {
    let icon: String
    let rate: String?
    let spoken: (String) -> String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
            Text(rate ?? "–")
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
        }
        .frame(height: 19)
        .accessibilityElement()
        .accessibilityLabel(spoken(rate ?? "–"))
    }
}

private struct TileCaption: View {
    let text: String

    @Environment(\.isNarrowPage) private var isNarrow

    var body: some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundStyle(.look(.secondary))
            .minimumScaleFactor(0.8)
            .padding(.top, isNarrow ? 3 : 6)
    }
}

private struct LevelBar: View {
    let level: Double
    let color: LookStyle.Role

    @Environment(\.look) private var look

    var body: some View {
        GeometryReader { area in
            Capsule()
                .fill(look.on(track: look.fill(of: .control)).color(color))
                .frame(width: area.size.width * min(max(level, 0), 1))
        }
        .frame(height: 5)
        .background(.look(.fill(.control)))
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

private struct Sparkline: View {
    let values: [Double]
    let top: Double

    var body: some View {
        Line(values: values, top: max(top, values.max() ?? 0))
            .stroke(.look(.accent), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .padding(1)
            .frame(height: 24)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        let values: [Double]
        let top: Double

        func path(in rect: CGRect) -> Path {
            let step = rect.width / CGFloat(SystemMonitor.longestLine - 1)
            let start = rect.maxX - step * CGFloat(values.count - 1)
            var path = Path()
            path.addLines(values.enumerated().map { index, value in
                CGPoint(x: start + step * CGFloat(index), y: rect.maxY - rect.height * value / top)
            })
            return path
        }
    }
}

private extension MemoryPressure {
    var title: String {
        switch self {
        case .normal: String(localized: "Pressure: normal")
        case .warning: String(localized: "Pressure: high")
        case .critical: String(localized: "Pressure: critical")
        }
    }

    var color: LookStyle.Role {
        switch self {
        case .normal: .visible(.sakinaGreen)
        case .warning: .visible(.sakinaGold)
        case .critical: .visible(.alertRed)
        }
    }
}

private extension PrayerTimeText {
    func percent(_ value: Int) -> String {
        value.formatted(.percent.locale(locale))
    }

    func gigabytes(_ bytes: UInt64) -> String {
        (Double(bytes) / 1_073_741_824).formatted(.number.precision(.fractionLength(1)).locale(locale))
    }

    func memorySize(_ bytes: UInt64) -> String {
        Int64(clamping: bytes).formatted(.byteCount(style: .memory, allowedUnits: .gb).locale(locale))
    }

    func rate(_ bytes: Double) -> String {
        let size = Int64(bytes).formatted(
            .byteCount(style: .decimal, allowedUnits: [.kb, .mb, .gb], spellsOutZero: false).locale(locale)
        )
        return String(localized: "\(size)/s", locale: locale)
    }

    func cycles(_ count: Int) -> String {
        String(localized: "\(number(count)) cycles (\(count))", locale: locale)
    }
}
