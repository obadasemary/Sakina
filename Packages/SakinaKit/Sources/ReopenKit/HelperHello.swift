import Foundation

public struct HelperHello: @unchecked Sendable {
    private let name: Notification.Name
    private let center: NotificationCenter

    public init(appIdentifier: String, center: NotificationCenter = DistributedNotificationCenter.default()) {
        name = Notification.Name("\(appIdentifier).helper-started")
        self.center = center
    }

    public func send(build: String) {
        if let center = center as? DistributedNotificationCenter {
            center.postNotificationName(name, object: build, userInfo: nil, deliverImmediately: true)
        } else {
            center.post(name: name, object: build)
        }
    }

    func isHeard(from build: String, within time: Duration, after action: () throws -> Void) async throws -> Bool {
        let (starts, heard) = AsyncStream<Void>.makeStream()
        let observer = center.addObserver(forName: name, object: nil, queue: nil) { notice in
            if notice.object as? String == build { heard.yield() }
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
