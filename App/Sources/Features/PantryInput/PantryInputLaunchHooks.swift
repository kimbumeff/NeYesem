import Foundation

/// UI-test hooks (only with `-uiTesting`): the simulator has no camera or microphone, so a scan
/// or a spoken sentence is injected from launch arguments.
/// - `-mockBarcode 8690504000006` — the barcode screen "scans" this code once on appear.
/// - `-mockVoice "iki kilo domates, bir litre süt ve on yumurta"` — the voice screen "hears" it.
enum PantryInputLaunchHooks {
    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-uiTesting")
    }

    static var mockBarcode: String? { value(after: "-mockBarcode") }
    static var mockVoice: String? { value(after: "-mockVoice") }

    private static func value(after flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard isUITesting, let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        let value = arguments[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
