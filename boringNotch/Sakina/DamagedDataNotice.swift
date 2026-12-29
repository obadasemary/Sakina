import AppKit
import SakinaKit
import SwiftUI

@MainActor
enum DamagedDataNotice {
    enum Source: String {
        case worship = "Worship"
        case planner = "Planner"
        case shelf = "Shelf"

        init?(storeName: String) {
            self.init(rawValue: String(storeName.prefix { $0 != "-" }))
        }

        var title: LocalizedStringKey {
            switch self {
            case .worship: "Worship marks"
            case .planner: "Tasks, habits and focus time"
            case .shelf: "Shelf items"
            }
        }
    }

    static let files = DamagedFiles(folder: .applicationSupportDirectory.appending(path: "Sakina/Damaged"))

    private static var window: NSWindow?

    static func showIfNeeded() {
        let isNewer = WorshipServices.shared.store.isFromNewerSakina || PlannerServices.shared.store.isFromNewerSakina
        _ = ShelfStateViewModel.shared
        let notices = files.unseen
        guard isNewer || !notices.isEmpty else { return }

        let window = NSWindow(
            contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = String(localized: "Saved data")
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.contentView = NSHostingView(rootView: DamagedDataView(
            sources: Set(notices.map(\.name)).sorted().compactMap(Source.init(storeName:)), isNewer: isNewer,
            showInFinder: { NSWorkspace.shared.activateFileViewerSelecting(notices.map(\.folder)) },
            close: {
                notices.forEach(files.markSeen)
                close()
            }
        ).environment(\.layoutDirection, CityCatalog.layoutDirection))
        window.setContentSize(window.contentView?.fittingSize ?? .zero)
        window.center()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private static func close() {
        window?.close()
        window = nil
    }
}

private struct DamagedDataView: View {
    let sources: [DamagedDataNotice.Source]
    let isNewer: Bool
    let showInFinder: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !sources.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Some saved data couldn't be read")
                        .font(.headline)
                    ForEach(sources, id: \.self) { source in
                        Label(source.title, systemImage: "exclamationmark.triangle")
                    }
                    Text("Sakina kept the damaged file and started a new one. Nothing was deleted.")
                        .foregroundStyle(.secondary)
                }
            }
            if isNewer {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your saved days are from a newer Sakina")
                        .font(.headline)
                    Text("Update Sakina to see your saved days. Until then, new entries aren't saved.")
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                if !sources.isEmpty {
                    Button("Show in Finder", action: showInFinder)
                }
                Button("OK", action: close)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 360, alignment: .leading)
        .padding(20)
    }
}
