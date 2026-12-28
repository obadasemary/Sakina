import Foundation

public enum InterfaceDirection {
    public static func follow(language: String) {
        let isRightToLeft = Locale.Language(identifier: language).characterDirection == .rightToLeft
        let defaults = UserDefaults.standard
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments["AppleTextDirection"] = isRightToLeft
        arguments["NSForceRightToLeftWritingDirection"] = isRightToLeft
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }
}
