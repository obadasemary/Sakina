import Foundation

public struct HelperHello: @unchecked Sendable {
    private let name: Notification.Name
    private let question: Notification.Name
    private let center: NotificationCenter

    public init(appIdentifier: String, center: NotificationCenter = DistributedNotificationCenter.default()) {
        name = Notification.Name("\(appIdentifier).helper-started")
        question = Notification.Name("\(appIdentifier).helper-question")
        self.center = center
    }

    public static func identity(build: String, app: URL) -> String {
        "\(build) \(app.resolvingSymlinksInPath().path)"
    }

    public func send(_ identity: String) {
        post(name, object: identity)
    }

    public func onQuestion(_ action: @escaping @Sendable () -> Void) -> any NSObjectProtocol {
        center.addObserver(forName: question, object: nil, queue: nil) { _ in action() }
    }

    func ask() {
        post(question, object: nil)
    }

    private func post(_ name: Notification.Name, object: String?) {
        if let center = center as? DistributedNotificationCenter {
            center.postNotificationName(name, object: object, userInfo: nil, deliverImmediately: true)
        } else {
            center.post(name: name, object: object)
        }
    }

    func isHeard(from identity: String, within time: Duration, after action: () throws -> Void) async throws -> Bool {
        let (starts, heard) = AsyncStream<Void>.makeStream()
        let observer = center.addObserver(forName: name, object: nil, queue: nil) { notice in
            if notice.object as? String == identity { heard.yield() }
        }
        defer { center.removeObserver(observer) }
        try action()
        let limit = Task {
            try await Task.sleep(for: time)
            heard.finish()
        }
        defer { limit.cancel() }
        for await _ in starts { return true }
        return false
    }
}
