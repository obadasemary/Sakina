import AppKit
import ReopenKit

@MainActor
final class Reopener {
    private static let suffix = ".reopener"

    private let app: URL
    private let appIdentifier: String
    private let identity: String
    private let store: URL
    private let goodbye: Goodbye
    private var policy: ReopenPolicy
    private var saved: ReopenRecord?
    private var timer: Timer?
    private var changes: NSKeyValueObservation?
    private var notices: [any NSObjectProtocol] = []
    private var stopSignal: (any DispatchSourceSignal)?

    init?(helper: Bundle) {
        guard let executable = helper.executableURL, let own = helper.bundleIdentifier, own.hasSuffix(Self.suffix)
        else { return nil }
        let identifier = String(own.dropLast(Self.suffix.count))
        app = executable.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        guard app.pathExtension == "app" else { return nil }
        appIdentifier = identifier
        identity = HelperHello.identity(
            build: helper.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "", app: app
        )
        store = .applicationSupportDirectory.appending(path: "Reopen.json")
        goodbye = Goodbye(appIdentifier: identifier)
        saved = (try? Data(contentsOf: store)).flatMap { try? JSONDecoder().decode(ReopenRecord.self, from: $0) }
        policy = ReopenPolicy(
            saved: saved, session: LoginSession.identifier ?? UUID().uuidString,
            running: Self.running(identifier, at: app), now: .now
        )
    }

    func start() {
        notices.append(goodbye.onReceive { [weak self] process in
            MainActor.assumeIsolated { self?.change { $0.saidGoodbye(process) } }
        })
        notices.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.change { $0.sessionIsEnding(now: .now) } }
        })
        notices.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.look() } })
        notices.append(NotificationCenter.default.addObserver(
            forName: .NSSystemClockDidChange, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.look() } })
        stopWhenAsked()
        changes = NSWorkspace.shared.observe(\.runningApplications, options: .initial) { [weak self] _, _ in
            DispatchQueue.main.async { self?.look() }
        }
        let hello = HelperHello(appIdentifier: appIdentifier)
        notices.append(hello.onQuestion { [identity] in hello.send(identity) })
        hello.send(identity)
    }

    private func stopWhenAsked() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.change { $0.helperIsStopping() } }
            exit(0)
        }
        source.resume()
        stopSignal = source
    }

    private static func running(_ identifier: String, at app: URL) -> [Int32: Date] {
        let copies = NSRunningApplication.runningApplications(withBundleIdentifier: identifier).filter { copy in
            !copy.isTerminated && copy.bundleURL.map { path($0) == path(app) } != false
        }
        return Dictionary(copies.map { ($0.processIdentifier, $0.launchDate ?? .now) }) { first, _ in first }
    }

    private static func path(_ url: URL) -> String { url.resolvingSymlinksInPath().path }

    private func look() {
        let running = Self.running(appIdentifier, at: app)
        change { $0.update(running: running, now: .now) }
    }

    private func change(_ action: (inout ReopenPolicy) -> Void) {
        action(&policy)
        save()
        timer?.invalidate()
        timer = policy.nextAttempt.map { date in
            let timer = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.attempt() }
            }
            RunLoop.main.add(timer, forMode: .common)
            return timer
        }
    }

    private func attempt() {
        look()
        var end: Date?
        change { end = $0.attempted(now: .now) }
        guard let end else { return }
        guard NSRunningApplication.runningApplications(withBundleIdentifier: appIdentifier).isEmpty else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        configuration.promptsUserIfNeeded = false
        NSWorkspace.shared.openApplication(at: app, configuration: configuration) { [weak self] opened, error in
            if let error { NSLog("Sakina was not opened again: \(error.localizedDescription)") }
            guard let process = opened?.processIdentifier else { return }
            DispatchQueue.main.async {
                self?.change { $0.opened(process, forEndAt: end, now: .now) }
                self?.look()
            }
        }
    }

    private func save() {
        guard policy.record != saved else { return }
        do {
            try FileManager.default.createDirectory(
                at: store.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try JSONEncoder().encode(policy.record).write(to: store, options: .atomic)
            saved = policy.record
        } catch {
            NSLog("The helper could not save: \(error.localizedDescription)")
        }
    }
}
