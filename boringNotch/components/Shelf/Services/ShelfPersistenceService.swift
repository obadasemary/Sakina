//
//  ShelfPersistenceService.swift
//  boringNotch
//
//  Created by Alexander on 2025-09-24.
//

import Foundation
import SakinaKit

// Access model types
@_exported import struct Foundation.URL


@MainActor
final class ShelfPersistenceService {
    static let shared = ShelfPersistenceService()

    private let list: SavedList<ShelfItem>

    private init() {
        let fm = FileManager.default
        let support = try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let dir = (support ?? fm.temporaryDirectory).appendingPathComponent("boringNotch", isDirectory: true).appendingPathComponent("Shelf", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        list = SavedList(
            url: dir.appendingPathComponent("items.json"), name: DamagedDataNotice.Source.shelf.rawValue,
            damagedFiles: DamagedDataNotice.files
        )
    }

    var isWhole: Bool { list.isWhole }

    func load() -> [ShelfItem] {
        list.load()
    }

    func save(_ items: [ShelfItem]) {
        list.save(items)
    }
}
