import Defaults
import SakinaKit
import SwiftUI
import UniformTypeIdentifiers

struct TabColumn: Hashable {
    let column: WideColumn
    let tab: WideTab
}

struct ColumnEditor: View {
    let tab: WideTab
    @Binding var columns: WideColumns
    @Binding var dragged: TabColumn?
    let width: Double

    @Default(.boringShelf) private var usesShelf
    @Default(.showsClock) private var showsClock
    @Default(.showCalendar) private var showsCalendar
    @State private var dropTarget: WideColumn?

    private var text: PrayerTimeText { PlannerServices.shared.timeText }

    var body: some View {
        let chosen = columns.chosen(in: tab)
        let icons = WideLayout(columns: columns.shown(in: tab, isAvailable: isAvailable), width: width).sideIcons
        LabeledContent(tab.title) {
            if tab == .home {
                addMenu
            }
        }
        ForEach(chosen.map { TabColumn(column: $0, tab: tab) }, id: \.self) { item in
            row(
                of: item.column, at: chosen.firstIndex(of: item.column) ?? 0,
                in: chosen, isIcon: icons.contains(item.column)
            )
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(columns.addable, id: \.self) { column in
                Button(column.title, systemImage: column.icon) { columns.add(column) }
            }
        } label: {
            Label("Add column", systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .tint(.secondary)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Add column")
        .accessibilityLabel("Add column")
        .disabled(columns.addable.isEmpty)
    }

    private func row(of column: WideColumn, at index: Int, in chosen: [WideColumn], isIcon: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: column.icon)
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(column.title)
                if let note = note(on: column, isIcon: isIcon) {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                RowButton(title: "Move up", icon: "chevron.up") { columns.move(column, by: -1, in: tab) }
                    .disabled(index == 0)
                RowButton(title: "Move down", icon: "chevron.down") { columns.move(column, by: 1, in: tab) }
                    .disabled(index == chosen.count - 1)
            }
            .accessibilityValue(text.progress(index + 1, of: chosen.count))
            if tab == .home {
                RowButton(title: "Remove", icon: "trash") { columns.remove(column, isAvailable: isAvailable) }
                    .disabled(!columns.canRemove(column, isAvailable: isAvailable))
            }
        }
        .padding(.leading, 16)
        .contentShape(Rectangle())
        .overlay(alignment: dropEdge(at: index, in: chosen)) {
            if dropTarget == column {
                Capsule()
                    .fill(Color.effectiveAccent)
                    .frame(height: 2)
                    .accessibilityHidden(true)
            }
        }
        .onDrag {
            DispatchQueue.main.async {
                dragged = TabColumn(column: column, tab: tab)
            }
            return .wideColumn
        }
        .onDrop(of: [.wideColumn], delegate: ColumnDrop(
            column: column, tab: tab, columns: $columns, dragged: $dragged, target: $dropTarget
        ))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(column.title)
    }

    private func note(on column: WideColumn, isIcon: Bool) -> LocalizedStringKey? {
        if !isAvailable(column) { return "Turned off" }
        return isIcon ? "Shows as an icon at this width" : nil
    }

    private func dropEdge(at index: Int, in chosen: [WideColumn]) -> Alignment {
        guard let dragged, let source = chosen.firstIndex(of: dragged.column) else { return .top }
        return source < index ? .bottom : .top
    }

    private func isAvailable(_ column: WideColumn) -> Bool {
        column.isAvailable(hasShelf: usesShelf, hasClock: showsClock || showsCalendar)
    }
}

private struct ColumnDrop: DropDelegate {
    let column: WideColumn
    let tab: WideTab
    @Binding var columns: WideColumns
    @Binding var dragged: TabColumn?
    @Binding var target: WideColumn?

    func validateDrop(info: DropInfo) -> Bool {
        dragged?.tab == tab
    }

    func dropEntered(info: DropInfo) {
        target = dragged?.column == column ? nil : column
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if target == column {
            target = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        target = nil
        guard let dragged, dragged.tab == tab else { return false }
        columns.move(dragged.column, to: column, in: tab)
        self.dragged = nil
        return true
    }
}

private extension UTType {
    static let wideColumn = UTType(exportedAs: "io.github.obadasemary.sakina.wide-column")
}

private extension NSItemProvider {
    static var wideColumn: NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(for: .wideColumn, visibility: .ownProcess) { completion in
            completion(Data(), nil)
            return nil
        }
        return provider
    }
}

private extension WideTab {
    var title: LocalizedStringKey {
        switch self {
        case .home: "Home"
        case .prayer: "Prayer"
        case .today: "Today"
        case .tools: "Tools"
        }
    }
}
