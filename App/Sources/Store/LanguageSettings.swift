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
        // Use the app's language negotiation, never the storefront or region.
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale(identifier: code).language.languageCode?.identifier == "tr" ? .tr : .en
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
            installLocalizationListLookups()
            isInstalled = true
        }
        languageBundle = Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))
        returnsKeys = languageBundle == nil && code == "tr"
    }

    /// Bundle for `String(appLocalized:)`: the chosen language's `.lproj`. For Turkish without a
    /// compiled folder, a bundle with no strings, so every lookup falls back to its Turkish key.
    static var strings: Bundle {
        if let languageBundle { return languageBundle }
        if returnsKeys { return keysOnly }
        return .main
    }

    private static let keysOnly: Bundle = Bundle(path: NSTemporaryDirectory()) ?? .main

    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        LocalizedBundle.resolved(key: key, value: value, table: tableName)
            ?? super.localizedString(forKey: key, value: value, table: tableName)
    }

    /// Newer Foundation and SwiftUI look strings up with an explicit localization list
    /// (`-localizedStringForKey:value:table:localizations:`, refined as `__localizedString` in Swift).
    /// Those lookups are answered from the chosen language too. Added at runtime so the original
    /// implementation stays reachable for anything this class does not resolve.
    private static func installLocalizationListLookups() {
        let selectors = [
            "localizedStringForKey:value:table:localizations:",
            "localizedStringForKey:value:table:localization:",
        ]
        for name in selectors {
            let selector = NSSelectorFromString(name)
            guard let original = class_getInstanceMethod(Bundle.self, selector),
                  let types = method_getTypeEncoding(original) else { continue }
            typealias Lookup = @convention(c) (AnyObject, Selector, NSString, NSString?, NSString?, AnyObject?) -> NSString
            let originalIMP = unsafeBitCast(method_getImplementation(original), to: Lookup.self)
            let block: @convention(block) (AnyObject, NSString, NSString?, NSString?, AnyObject?) -> NSString = {
                object, key, value, table, localizations in
                if let hit = resolved(key: key as String, value: value as String?, table: table as String?) {
                    return hit as NSString
                }
                return originalIMP(object, selector, key, value, table, localizations)
            }
            class_addMethod(LocalizedBundle.self, selector, imp_implementationWithBlock(block), types)
        }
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
