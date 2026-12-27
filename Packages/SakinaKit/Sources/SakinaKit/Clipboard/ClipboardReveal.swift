public struct ClipboardReveal: Equatable, Sendable {
    private var sizeIsWide: Bool?

    public init() {}

    public func showsItems(isWide: Bool) -> Bool {
        sizeIsWide == isWide
    }

    public mutating func choosePage(isClipboard: Bool, isWide: Bool, isLocked: Bool) {
        sizeIsWide = isClipboard && !isWide && !isLocked ? false : nil
    }

    public mutating func clickCover(isWide: Bool, isLocked: Bool) {
        sizeIsWide = isLocked ? nil : isWide
    }

    public mutating func cover() {
        sizeIsWide = nil
    }
}
