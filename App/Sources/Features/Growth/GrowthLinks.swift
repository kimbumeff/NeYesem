import Foundation
import NeYesemCore

/// Public links used by sharing and invites. Shares never point at the GitHub Pages host:
/// recipes travel as a picture plus the recipe text, invites point at the App Store page.
enum GrowthLinks {
    static var appStore: URL {
        let link = ContentLocale.current == .tr
            ? "https://apps.apple.com/tr/app/id6800510968"
            : "https://apps.apple.com/app/id6800510968"
        return URL(string: link)!
    }
    /// Short form printed on share cards.
    static var displayHost: String { String(appLocalized: "Ne Yesem?") + " · App Store" }
}
