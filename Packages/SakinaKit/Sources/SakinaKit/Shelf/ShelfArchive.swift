import Foundation

public enum ShelfArchive {
    public static func arguments(for name: String, isFolder: Bool, archive: URL) -> [String] {
        [isFolder ? "-r" : "-j", "-q", archive.path, "./\(name)"]
    }
}
