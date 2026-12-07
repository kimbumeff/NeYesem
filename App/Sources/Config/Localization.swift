import Foundation

extension String {
    /// Treats the string as a Turkish catalog key that is only known at runtime and returns its
    /// translation, e.g. `category.displayName.localizedKey`.
    ///
    /// NeYesemCore has no resources, so its display names (categories, units, aisles, allergens ...)
    /// stay Turkish and are localized here, at display time. `tools/extract_strings.py` puts Core's
    /// `displayName` / `title` / `message` literals into the catalog. Unknown keys (user data) come
    /// back unchanged, and no format specifiers are processed, so this is safe on any string.
    var localizedKey: String {
        Bundle.main.localizedString(forKey: self, value: self, table: nil)
    }
}
