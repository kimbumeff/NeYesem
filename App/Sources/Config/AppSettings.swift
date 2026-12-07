import Foundation
import Observation

/// User-facing app settings persisted in `UserDefaults`.
///
/// Inject with `@Environment(AppSettings.self) private var settings` and bind a toggle with
/// `@Bindable var settings = settings; Toggle("…", isOn: $settings.analyticsEnabled)`.
/// `NeYesemApp` observes `analyticsEnabled` and applies it to Analytics/Crashlytics at once.
@MainActor
@Observable
final class AppSettings {
    static let analyticsEnabledKey = "settings.analyticsEnabled"

    @ObservationIgnored private let defaults: UserDefaults

    /// Anonymous usage analytics + crash reports. Default ON; turning it off stops Analytics
    /// immediately and Crashlytics at the latest on the next launch.
    var analyticsEnabled: Bool {
        didSet {
            guard analyticsEnabled != oldValue else { return }
            defaults.set(analyticsEnabled, forKey: Self.analyticsEnabledKey)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        analyticsEnabled = defaults.object(forKey: Self.analyticsEnabledKey) as? Bool ?? true
    }
}
