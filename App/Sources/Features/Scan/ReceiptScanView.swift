import SwiftUI

/// "Fişten Ekle": photo of a grocery receipt → AI reads the food lines → the same review screen
/// as the photo scan. Push it inside an existing `NavigationStack`.
///
/// - Parameter onDone: called after the reviewed items were added; pops this screen when `nil`.
struct ReceiptScanView: View {
    @Environment(\.dismiss) private var dismiss
    private let onDone: (() -> Void)?

    init(onDone: (() -> Void)? = nil) {
        self.onDone = onDone
    }

    var body: some View {
        ScanFlowView(mode: .receipt) {
            if let onDone {
                onDone()
            } else {
                dismiss()
            }
        }
    }
}
