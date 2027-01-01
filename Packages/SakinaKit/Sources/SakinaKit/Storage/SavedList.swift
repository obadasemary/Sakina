import Foundation
import os

public final class SavedList<Item: Codable> {
    private let url: URL
    private let name: String
    private let damagedFiles: DamagedFiles
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let log = Logger(subsystem: "SakinaKit", category: "SavedList")
    private var isProtected = false
    public private(set) var isWhole = false

    public init(url: URL, name: String, damagedFiles: DamagedFiles) {
        self.url = url
        self.name = name
        self.damagedFiles = damagedFiles
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    public func load() -> [Item] {
        guard FileManager.default.fileExists(atPath: url.path) else {
            isWhole = true
            return []
        }
        var items: [Item] = []
        do {
            let data = try Data(contentsOf: url)
            if let items = try? decoder.decode([Item].self, from: data) {
                isWhole = true
                return items
            }
            items = readableItems(in: data)
            try damagedFiles.setAside([url], as: name)
            log.error("\(self.name, privacy: .public) was damaged; \(items.count) items could be read")
            save(items)
        } catch {
            isProtected = true
            log.error("\(self.name, privacy: .public) cannot be read or set aside: \((error as NSError).code)")
        }
        return items
    }

    public func save(_ items: [Item]) {
        guard !isProtected else { return }
        do {
            try encoder.encode(items).write(to: url, options: .atomic)
        } catch {
            log.error("\(self.name, privacy: .public) was not saved: \((error as NSError).code)")
        }
    }

    private func readableItems(in data: Data) -> [Item] {
        let values = (try? JSONSerialization.jsonObject(with: data)) as? [Any] ?? []
        return values.compactMap { value in
            guard JSONSerialization.isValidJSONObject(value),
                  let data = try? JSONSerialization.data(withJSONObject: value) else { return nil }
            return try? decoder.decode(Item.self, from: data)
        }
    }
}
