import Foundation
import SakinaKit
import Testing

@Suite(.serialized)
struct InterfaceDirectionTests {
    private let keys = ["AppleTextDirection", "NSForceRightToLeftWritingDirection"]

    @Test(arguments: [("ar", true), ("ar-EG", true), ("he", true), ("en", false), ("tr", false)])
    func macOSFollowsTheLanguageOfTheApp(language: String, isRightToLeft: Bool) {
        InterfaceDirection.follow(language: language)
        for key in keys {
            #expect(UserDefaults.standard.object(forKey: key) as? Bool == isRightToLeft)
        }
    }

    @Test func otherLaunchArgumentsStayAndNothingIsSaved() {
        let domain = UserDefaults.argumentDomain
        let before = UserDefaults.standard.volatileDomain(forName: domain)
        defer { UserDefaults.standard.setVolatileDomain(before, forName: domain) }
        UserDefaults.standard.setVolatileDomain(before.merging(["AppleLanguages": ["ar"]]) { $1 }, forName: domain)
        InterfaceDirection.follow(language: "ar")
        #expect(UserDefaults.standard.volatileDomain(forName: domain)["AppleLanguages"] as? [String] == ["ar"])
        let process = ProcessInfo.processInfo.processName
        let saved = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? process) ?? [:]
        #expect(keys.allSatisfy { saved[$0] == nil })
    }
}
