import Foundation
import NeYesemCore
import Observation
import ObjectiveC

/// The app's own language (Türkçe / English), chosen on the first onboarding page or in Profile,
/// independent of the phone's language.
///
/// Switching takes effect at once: interface strings are read from the chosen `.lproj` (see
/// `LocalizedBundle`), bundled recipes and guides switch through `ContentLocale`, and the root
/// views are rebuilt (`.id(language)`). `AppleLanguages` is also written so the next launch starts
/// natively in that language.
@MainActor
@Observable
final class LanguageSettings {
    static let storageKey = "app.language"

    private(set) var language: ContentLanguage
    /// True once the user picked a language themselves (otherwise it follows the phone).
    private(set) var hasChosen: Bool

    private let defaults: UserDefaults
    /// UI tests must not leave a choice behind for the next test on the same simulator.
    private let persists: Bool

    init(defaults: UserDefaults = .standard, arguments: [String] = ProcessInfo.processInfo.arguments) {
        self.defaults = defaults
        persists = !arguments.contains("-uiTesting")
        let stored = persists ? defaults.string(forKey: Self.storageKey).flatMap(ContentLanguage.init(rawValue:)) : nil
        language = stored ?? Self.systemLanguage
        hasChosen = stored != nil
        apply()
    }

    /// The language iOS picked for the app ("tr" for a Turkish phone, "en" otherwise).
    static var systemLanguage: ContentLanguage {
        let code = Bundle.main.preferredLocalizations.first ?? "tr"
        return code.hasPrefix("tr") ? .tr : .en
    }

    func select(_ newLanguage: ContentLanguage) {
        hasChosen = true
        guard newLanguage != language else {
            persist()
            return
        }
        language = newLanguage
        persist()
        apply()
    }

    private func persist() {
        guard persists else { return }
        defaults.set(language.rawValue, forKey: Self.storageKey)
        defaults.set([language.rawValue], forKey: "AppleLanguages")
    }

    private func apply() {
        ContentLocale.current = language
        LocalizedBundle.use(language.rawValue)
    }
}

/// Serves `Bundle.main` strings from the chosen language's `.lproj`, so a language switch shows
/// up without relaunching. Falls back to the normal lookup when the folder is missing.
final class LocalizedBundle: Bundle {
    private static var languageBundle: Bundle?
    /// Turkish is the source language: its keys are the Turkish text itself.
    private static var returnsKeys = false
    private static var isInstalled = false

    static func use(_ code: String) {
        if !isInstalled {
            object_setClass(Bundle.main, LocalizedBundle.self)
            isInstalled = true
        }
        languageBundle = Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))
        returnsKeys = languageBundle == nil && code == "tr"
    }

    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        LocalizedBundle.resolved(key: key, value: value, table: tableName)
            ?? super.localizedString(forKey: key, value: value, table: tableName)
    }

    /// Newer Foundation and SwiftUI look strings up with an explicit localization list; answer
    /// those lookups from the chosen language too.
    @objc(localizedStringForKey:value:table:localizations:)
    func neyesemLocalizedString(forKey key: String, value: String?, table tableName: String?, localizations: Any?) -> String {
        LocalizedBundle.resolved(key: key, value: value, table: tableName)
            ?? super.localizedString(forKey: key, value: value, table: tableName)
    }

    @objc(localizedStringForKey:value:table:localization:)
    func neyesemLocalizedString(forKey key: String, value: String?, table tableName: String?, localization: Any?) -> String {
        LocalizedBundle.resolved(key: key, value: value, table: tableName)
            ?? super.localizedString(forKey: key, value: value, table: tableName)
    }

    private static func resolved(key: String, value: String?, table tableName: String?) -> String? {
        if let bundle = languageBundle {
            return bundle.localizedString(forKey: key, value: value, table: tableName)
        }
        if returnsKeys, tableName == nil || tableName == "Localizable" {
            return key
        }
        return nil
    }
}
