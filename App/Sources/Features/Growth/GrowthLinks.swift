import Foundation

/// Public links used by sharing and invites. Shares never point at the GitHub Pages host:
/// recipes travel as a picture plus the recipe text, invites point at the App Store page.
enum GrowthLinks {
    /// The app's App Store page (Turkish storefront).
    static let appStore = URL(string: "https://apps.apple.com/tr/app/id6800510968")!
    /// Short form printed on share cards.
    static let displayHost = "Ne Yesem? · App Store"
}
