import Foundation
import SakinaKit
import Testing

struct ShelfFileTests {
    private static let zip = URL(fileURLWithPath: "/usr/bin/zip")
    private static let unzip = URL(fileURLWithPath: "/usr/bin/unzip")

    @discardableResult
    private func run(_ tool: URL, _ arguments: [String], in folder: URL) throws -> (status: Int32, output: String) {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = tool
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, output)
    }

    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    @Test(arguments: ["-notes.txt", "--help", "-TT", "notes.txt", "صور.txt", "a b.txt"])
    func aFileIsCompressedUnderItsOwnName(name: String) throws {
        try withFolder { folder in
            try Data("text".utf8).write(to: folder.appending(path: name))
            let archive = folder.appending(path: "result.zip")
            let arguments = ShelfArchive.arguments(for: name, isFolder: false, archive: archive)
            #expect(try run(Self.zip, arguments, in: folder).status == 0)
            try FileManager.default.removeItem(at: folder.appending(path: name))
            try run(Self.unzip, ["-q", archive.path], in: folder)
            #expect(try String(contentsOf: folder.appending(path: name), encoding: .utf8) == "text")
        }
    }

    @Test(arguments: ["-photos", "photos"])
    func aFolderIsCompressedWithItsName(name: String) throws {
        try withFolder { folder in
            let source = folder.appending(path: name)
            try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
            try Data("text".utf8).write(to: source.appending(path: "-inside.txt"))
            let archive = folder.appending(path: "result.zip")
            let arguments = ShelfArchive.arguments(for: name, isFolder: true, archive: archive)
            #expect(try run(Self.zip, arguments, in: folder).status == 0)
            let listed = try run(Self.unzip, ["-Z1", archive.path], in: folder).output
            #expect(listed.split(separator: "\n") == ["\(name)/", "\(name)/-inside.txt"])
        }
    }

    @Test(arguments: [
        "https://example.com/?a=1&b=2",
        "https://example.com/?q=%3Ctag%3E&x='y'",
        "https://example.com/",
        "mailto:someone@example.com?subject=a&body=b",
    ])
    func aLinkFileKeepsTheWholeAddress(address: String) throws {
        let link = try #require(URL(string: address))
        let content = try PropertyListSerialization.propertyList(from: WeblocFile.data(for: link), format: nil)
        #expect(content as? [String: String] == ["URL": address])
    }
}
