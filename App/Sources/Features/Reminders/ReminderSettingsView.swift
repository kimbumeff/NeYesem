import NeYesemCore
import SwiftUI

/// "Bildirimler": pushed from Profil. Every reminder is off until the user turns it on;
/// permission is requested at that moment, never at launch.
struct ReminderSettingsView: View {
    @Environment(ReminderScheduler.self) private var scheduler
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            introSection
            if scheduler.permission == .denied {
                permissionSection
            }
            finishUpSection
            expirySection
            dinnerSection
            shoppingSection
        }
        .readableContentWidth()
        .paperBackground()
        .tint(Color.olive)
        .animation(.easeOut(duration: 0.2), value: scheduler.settings)
        .animation(.easeOut(duration: 0.2), value: scheduler.permission)
        .animation(.easeOut(duration: 0.2), value: scheduler.expiryRemindersEnabled)
        .navigationTitle("Bildirimler")
        .task { await scheduler.refreshAuthorizationStatus() }
    }

    // MARK: Sections

    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("Ne zaman haber verelim?")
                    .font(.display(22))
                    .foregroundStyle(Color.ink)
                Text("Sadece açtığın hatırlatmalar gelir. Hepsi bu cihazda hazırlanır.")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
        }
    }

    private var permissionSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label("Bildirim izni kapalı", systemImage: "bell.slash")
                    .font(.headline)
                    .foregroundStyle(Color.tomato)
                Text("Hatırlatmaların gelebilmesi için Ayarlar'dan Ne Yesem? bildirimlerine izin vermen gerekiyor.")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Ayarlar'dan izin ver", action: openSettings)
                    .buttonStyle(PrimaryButtonStyle(color: .tomato))
                    .accessibilityIdentifier("reminders.openSettings")
            }
            .padding(.vertical, 6)
        }
    }

    private var finishUpSection: some View {
        Section {
            reminderToggle(
                .finishUp,
                title: String(localized: "Bunları bitirelim"),
                subtitle: String(localized: "Birkaç gündür bekleyen taze ürünler")
            )
            if scheduler.settings.finishUpEnabled {
                timePicker(.finishUp)
            }
        } header: {
            Text("Gıda israfı")
        } footer: {
            Text("En az \(ReminderPlanner.waitingThresholdDays) gündür dolabında duran taze ürünler için günde en fazla bir kez haber veririz. Bekleyen ürün yoksa bildirim gelmez.")
        }
    }

    private var expirySection: some View {
        Section {
            Toggle(isOn: expiryBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Son kullanma hatırlatmaları")
                        .foregroundStyle(Color.ink)
                    Text("Bozulmadan bir gün önce, sabah 09:00'da")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .accessibilityIdentifier("reminders.expiry.toggle")
        } footer: {
            Text("Aynı gün bozulacak ürünleri tek bildirimde toplarız. Tarihleri Dolabım'da ürüne dokunarak değiştirebilirsin.")
        }
    }

    private var dinnerSection: some View {
        Section {
            reminderToggle(
                .dinner,
                title: String(localized: "Akşam ne pişirsem?"),
                subtitle: String(localized: "Dolabındakilerle yapabileceklerin")
            )
            if scheduler.settings.dinnerEnabled {
                timePicker(.dinner)
            }
        } header: {
            Text("Her gün")
        } footer: {
            Text("Seçtiğin saatte, elindekilerle hemen yapabileceğin tarif sayısını söyleriz.")
        }
    }

    private var shoppingSection: some View {
        Section {
            reminderToggle(
                .shopping,
                title: String(localized: "Alışveriş listesi"),
                subtitle: String(localized: "Haftada bir hatırlatma")
            )
            if scheduler.settings.shoppingEnabled {
                Picker("Gün", selection: weekdayBinding) {
                    ForEach(ReminderSettings.weekdayOrder, id: \.self) { weekday in
                        Text(ReminderSettings.weekdayName(weekday)).tag(weekday)
                    }
                }
                .accessibilityIdentifier("reminders.shopping.weekday")
                timePicker(.shopping)
            }
        } header: {
            Text("Her hafta")
        } footer: {
            Text("Listende alınacak ürün yoksa hatırlatma gelmez.")
        }
    }

    // MARK: Rows

    private func reminderToggle(_ kind: ReminderKind, title: String, subtitle: String) -> some View {
        Toggle(isOn: enabledBinding(kind)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(Color.ink)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .accessibilityIdentifier("reminders.\(kind.rawValue).toggle")
    }

    private func timePicker(_ kind: ReminderKind) -> some View {
        DatePicker("Saat", selection: timeBinding(kind), displayedComponents: .hourAndMinute)
            .accessibilityIdentifier("reminders.\(kind.rawValue).time")
    }

    // MARK: Bindings

    private func enabledBinding(_ kind: ReminderKind) -> Binding<Bool> {
        Binding(
            get: { scheduler.settings.isEnabled(kind) },
            set: { newValue in
                Task { await scheduler.setEnabled(kind, newValue) }
            }
        )
    }

    private var expiryBinding: Binding<Bool> {
        Binding(
            get: { scheduler.expiryRemindersEnabled },
            set: { newValue in
                Task { await scheduler.setExpiryRemindersEnabled(newValue) }
            }
        )
    }

    private func timeBinding(_ kind: ReminderKind) -> Binding<Date> {
        Binding(
            get: { scheduler.settings.time(for: kind).date(on: Date(), calendar: .current) },
            set: { scheduler.setTime(ReminderTime(date: $0, calendar: .current), for: kind) }
        )
    }

    private var weekdayBinding: Binding<Int> {
        Binding(
            get: { scheduler.settings.shoppingWeekday },
            set: { scheduler.setShoppingWeekday($0) }
        )
    }

    private func openSettings() {
        guard let url = ReminderScheduler.settingsURL else { return }
        openURL(url)
    }
}

#Preview {
    NavigationStack {
        ReminderSettingsView()
    }
    .environment(ReminderScheduler(isEnabled: false))
}
