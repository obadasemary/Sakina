public enum WideNotch {
    public static let shares = 55...85
    public static let shareStep = 5
    public static let defaultShare = 70
    public static let minimumWidth: Double = 822
    public static let extraHoverDelay = 0.3
    public static let narrowPageLimit: Double = 480

    public static func width(onScreen screen: Double, share: Int) -> Double {
        let share = min(max(share, shares.lowerBound), shares.upperBound)
        let steps = (share - shares.lowerBound + shareStep / 2) / shareStep
        let width = (screen * Double(shares.lowerBound + steps * shareStep) / 100).rounded()
        return min(max(width, minimumWidth), screen)
    }
}
