import CoreData
import Foundation
import os
import SwiftData

@MainActor @Observable
final class StoreFile {
    private(set) var isSaving: Bool
    private(set) var revision = 0

    let container: ModelContainer
    let isOnDisk: Bool
    let isFromNewerSakina: Bool

    private static let log = Logger(subsystem: "SakinaKit", category: "StoreFile")
    @ObservationIgnored private let copies: DailyCopies
    @ObservationIgnored private var copiedDay: String?

    init(
        _ version: any VersionedSchema.Type, migrations: (any SchemaMigrationPlan.Type)? = nil,
        url: URL, load: (ModelContext) throws -> Void
    ) {
        let schema = Schema(versionedSchema: version)
        copies = DailyCopies(of: url)
        isFromNewerSakina = Self.isFromNewerVersion(url, than: schema.version)
        do {
            guard !isFromNewerSakina else { throw CocoaError(.persistentStoreIncompatibleVersionHash) }
            try Self.prepare(url, copies: copies)
            let container = try Self.container(for: schema, migrations: migrations, at: url)
            try load(ModelContext(container))
            self.container = container
            isOnDisk = true
        } catch {
            let reason = error as NSError
            Self.log.error("""
                \(url.lastPathComponent, privacy: .public) was not opened: \
                \(reason.domain, privacy: .public) \(reason.code)
                """)
            container = Self.temporaryContainer(for: schema, named: url.lastPathComponent)
            isOnDisk = false
        }
        isSaving = isOnDisk
    }

    func save(_ write: (ModelContext) throws -> Void, onSaved: () -> Void = {}) {
        do {
            let context = ModelContext(container)
            try write(context)
            try context.save()
            onSaved()
            isSaving = isOnDisk
            copyOncePerDay()
        } catch {
            isSaving = false
        }
        revision += 1
    }

    private func copyOncePerDay() {
        let now = Date.now
        let day = DailyCopies.day(of: now)
        guard isOnDisk, copiedDay != day else { return }
        copiedDay = day
        copies.make(on: now)
    }

    func noteUnreadable() {
        revision += 1
    }

    private static func prepare(_ url: URL, copies: DailyCopies) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        switch SQLiteFile.health(of: url) {
        case .sound:
            copies.make(on: .now)
        case .damaged:
            let name = url.deletingPathExtension().lastPathComponent
            try DamagedFiles(beside: url).setAside(copies.all + SQLiteFile.companions(of: url).reversed(), as: name)
            log.error("\(name, privacy: .public) was damaged and set aside")
        case .unknown:
            break
        }
    }

    private static func container(
        for schema: Schema, migrations: (any SchemaMigrationPlan.Type)?, at url: URL
    ) throws -> ModelContainer {
        try ModelContainer(
            for: schema, migrationPlan: migrations,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
    }

    private static func isFromNewerVersion(_ url: URL, than version: Schema.Version) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        let versions = metadata?[NSStoreModelVersionIdentifiersKey] as? [String] ?? []
        let current = "\(version.major).\(version.minor).\(version.patch)"
        return versions.contains {
            $0.first?.isNumber == true && $0.compare(current, options: .numeric) == .orderedDescending
        }
    }

    private static func temporaryContainer(for schema: Schema, named name: String) -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            ))
        } catch {
            fatalError("\(name) cannot be kept in memory: \(error)")
        }
    }
}
