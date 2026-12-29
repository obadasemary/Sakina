import Foundation

public enum WeblocFile {
    public static func data(for link: URL) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: ["URL": link.absoluteString], format: .xml, options: 0)
    }
}
