import NeYesemCore
import SwiftUI

/// Small pill next to a pantry item: "3 gün kaldı", "Yarın", "Bugün", "Geçti".
struct FreshnessBadge: View {
    let daysLeft: Int

    private var freshness: Freshness { ShelfLife.freshness(daysLeft: daysLeft) }

    var body: some View {
        Text(ShelfLife.badgeText(daysLeft: daysLeft))
            .font(.system(.caption2, design: .rounded, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(freshness.badgeTint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(freshness.badgeTint.opacity(0.13), in: Capsule())
            .fixedSize()
    }
}

extension Freshness {
    var badgeTint: Color {
        switch self {
        case .taze: return .olive
        case .yakinda: return .amber
        case .bugun: return .tomato
        case .gecti: return .tomatoDeep
        }
    }
}

extension StorageLocation {
    var storageSymbol: String {
        switch self {
        case .dolap: return "cabinet"
        case .buzdolabi: return "refrigerator"
        case .dondurucu: return "snowflake"
        }
    }
}
