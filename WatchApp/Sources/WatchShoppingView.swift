import SwiftUI

/// The shopping list on the wrist: pending items grouped by aisle, tap to put one in the basket.
struct WatchShoppingView: View {
    @Environment(WatchKitchenModel.self) private var model

    var body: some View {
        Group {
            if model.items.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .navigationTitle("Alışveriş")
        .containerBackground(WatchPalette.tomato.opacity(0.35).gradient, for: .navigation)
    }

    private var list: some View {
        List {
            if model.pendingGroups.isEmpty {
                Section {
                    allDoneRow
                }
            }
            ForEach(model.pendingGroups) { group in
                Section {
                    ForEach(group.items) { item in
                        WatchShoppingRow(item: item, isChecked: false) { model.toggle(item) }
                    }
                } header: {
                    Text(group.title)
                        .foregroundStyle(WatchPalette.saffron)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            if !model.checkedItems.isEmpty {
                Section {
                    ForEach(model.checkedItems) { item in
                        WatchShoppingRow(item: item, isChecked: true) { model.toggle(item) }
                    }
                } header: {
                    Text("Sepette")
                        .foregroundStyle(WatchPalette.olive)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            Section {
                WatchSyncFooter(
                    lastSync: model.lastSync,
                    isPhoneReachable: model.isPhoneReachable,
                    hasUnconfirmedChecks: model.hasUnconfirmedChecks
                )
            }
        }
        .accessibilityIdentifier("watch.shopping.list")
    }

    private var allDoneRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "basket.fill")
                .foregroundStyle(WatchPalette.olive)
            Text("Hepsi sepette, afiyet olsun!")
                .font(.footnote)
                .foregroundStyle(WatchPalette.ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch.shopping.allDone")
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: model.lastSync == nil ? "iphone.and.arrow.forward" : "cart")
                    .font(.system(size: 32))
                    .foregroundStyle(WatchPalette.tomato)
                    .accessibilityHidden(true)
                Text(model.lastSync == nil ? "Telefonu bekliyoruz" : "Liste boş")
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(WatchPalette.ink)
                Text(model.lastSync == nil
                     ? "Ne Yesem'i iPhone'da bir kez aç, alışveriş listen buraya gelsin."
                     : "Telefonda listeye bir şey eklediğinde burada görünür.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(WatchPalette.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch.shopping.empty")
    }
}

struct WatchShoppingRow: View {
    let item: WatchShoppingItem
    let isChecked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChecked ? WatchPalette.olive : WatchPalette.saffron)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .font(.body)
                        .strikethrough(isChecked)
                        .foregroundStyle(isChecked ? WatchPalette.inkSoft : WatchPalette.ink)
                        .lineLimit(2)
                    if let amount = item.amount {
                        Text(amount)
                            .font(.caption2)
                            .foregroundStyle(WatchPalette.inkSoft)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .listRowBackground(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(WatchPalette.card.opacity(isChecked ? 0.6 : 1))
        )
        .accessibilityLabel(item.amount.map { "\(item.name), \($0)" } ?? item.name)
        .accessibilityValue(isChecked ? "Sepette" : "Alınacak")
        .accessibilityHint(isChecked ? "Geri almak için dokun" : "Sepete koymak için dokun")
        .accessibilityIdentifier("watch.shopping.item.\(item.id.uuidString)")
    }
}

struct WatchSyncFooter: View {
    let lastSync: Date?
    let isPhoneReachable: Bool
    let hasUnconfirmedChecks: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(
                isPhoneReachable ? "Telefon bağlı" : "Telefon uzakta",
                systemImage: isPhoneReachable ? "iphone" : "iphone.slash"
            )
            .font(.caption2)
            .foregroundStyle(isPhoneReachable ? WatchPalette.olive : WatchPalette.inkSoft)
            if let lastSync {
                Text("Son güncelleme \(lastSync.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(WatchPalette.inkSoft)
            }
            if hasUnconfirmedChecks {
                Text("İşaretlerin telefona iletilecek.")
                    .font(.caption2)
                    .foregroundStyle(WatchPalette.saffron)
            }
        }
        .listRowBackground(Color.clear)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch.shopping.syncStatus")
    }
}
