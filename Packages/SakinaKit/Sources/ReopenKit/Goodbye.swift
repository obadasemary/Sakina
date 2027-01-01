import Foundation

public struct Goodbye: Sendable {
    private let name: Notification.Name

    public init(appIdentifier: String) {
        name = Notification.Name("\(appIdentifier).goodbye")
    }

    public func send() {
        DistributedNotificationCenter.default().postNotificationName(
            name, object: String(ProcessInfo.processInfo.processIdentifier), userInfo: nil, deliverImmediately: true
        )
    }

    public func onReceive(_ action: @escaping @Sendable (Int32) -> Void) -> any NSObjectProtocol {
        DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) { notice in
            if let process = (notice.object as? String).flatMap(Int32.init) { action(process) }
        }
    }
}
