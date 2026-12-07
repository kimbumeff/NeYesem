import SwiftUI
import WidgetKit

@main
struct NeYesemWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SuggestionWidget()
        ExpiringWidget()
        ShoppingWidget()
        CookingLiveActivityWidget()
    }
}
