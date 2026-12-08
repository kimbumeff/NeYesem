import NeYesemCore
import SwiftUI

/// "Bildirimler": pushed from Profil. Every reminder is off until the user turns it on;
/// permission is requested at that moment, never at launch.
struct ReminderSettingsView: View {
    @Environment(ReminderScheduler.self) private var scheduler
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            introSection
            if scheduler.permission == .denied {
                permissionSection
            }
            finishUpSection
            expirySection
            dinnerSection
            shoppingSection
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, Theme.minRowHeight)
        .readableContentWidth()
        .paperBackground()
        .tint(Color.cobalt)
        .motion(.state, value: scheduler.settings)
        .motion(.state, value: scheduler.permission)
        .motion(.state, value: scheduler.expiryRemindersEnabled)
        .navigationTitle("Bildirimler")
        .navigationBarTitleDisplayMode(.inline)
        .task { await scheduler.refreshAuthorizationStatus() }
    }

    // MARK: Sections

    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.s2) {
                Text("Ne zaman haber verelim?")
                    .typeStyle(.title1)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Sadece açtığın hatırlatmalar gelir. Hepsi bu cihazda hazırlanır.")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, Space.s4)
            .profileRow(separator: false)
        }
    }

    private var permissionSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.s3) {
                Kicker(String(localized: "Bildirim izni kapalı"), color: .accent)
                Text("Hatırlatmaların gelebilmesi için Ayarlar'dan Ne Yesem? bildirimlerine izin vermen gerekiyor.")
                    .typeStyle(.callout)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Ayarlar'dan izin ver", action: openSettings)
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("reminders.openSettings")
            }
            .padding(.vertical, Space.s3)
            .profileRow(separator: false)
        }
    }

    private var finishUpSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Gıda israfı"))
                .profileRow(separator: false)
            reminderToggle(
                .finishUp,
                title: String(localized: "Bunları bitirelim"),
                subtitle: String(localized: "Birkaç gündür bekleyen taze ürünler")
            )
            if scheduler.settings.finishUpEnabled {
                timePicker(.finishUp)
            }
            ProfileFootnote(text: String(localized: "En az \(ReminderPlanner.waitingThresholdDays) gündür dolabında duran taze ürünler için günde en fazla bir kez haber veririz. Bekleyen ürün yoksa bildirim gelmez."))
                .profileRow(separator: false)
        }
    }

    private var expirySection: some View {
        Section {
            FolioToggleRow(
                String(localized: "Son kullanma hatırlatmaları"),
                detail: String(localized: "Bozulmadan bir gün önce, sabah 09:00'da"),
                isOn: expiryBinding
            )
            .accessibilityIdentifier("reminders.expiry.toggle")
            .profileRow()
            ProfileFootnote(text: String(localized: "Aynı gün bozulacak ürünleri tek bildirimde toplarız. Tarihleri Dolabım'da ürüne dokunarak değiştirebilirsin."))
                .profileRow(separator: false)
        }
    }

    private var dinnerSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Her gün"))
                .profileRow(separator: false)
            reminderToggle(
                .dinner,
                title: String(localized: "Akşam ne pişirsem?"),
                subtitle: String(localized: "Dolabındakilerle yapabileceklerin")
            )
            if scheduler.settings.dinnerEnabled {
                timePicker(.dinner)
            }
            ProfileFootnote(text: String(localized: "Seçtiğin saatte, elindekilerle hemen yapabileceğin tarif sayısını söyleriz."))
                .profileRow(separator: false)
        }
    }

    private var shoppingSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Her hafta"))
                .profileRow(separator: false)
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
                .typeStyle(.body)
                .accessibilityIdentifier("reminders.shopping.weekday")
                .profileRow()
                timePicker(.shopping)
            }
            ProfileFootnote(text: String(localized: "Listende alınacak ürün yoksa hatırlatma gelmez."))
                .padding(.bottom, Space.s6)
                .profileRow(separator: false)
        }
    }

    // MARK: Rows

    private func reminderToggle(_ kind: ReminderKind, title: String, subtitle: String) -> some View {
        FolioToggleRow(title, detail: subtitle, isOn: enabledBinding(kind))
            .accessibilityIdentifier("reminders.\(kind.rawValue).toggle")
            .profileRow()
    }

    private func timePicker(_ kind: ReminderKind) -> some View {
        DatePicker("Saat", selection: timeBinding(kind), displayedComponents: .hourAndMinute)
            .typeStyle(.body)
            .foregroundStyle(Color.ink)
            .accessibilityIdentifier("reminders.\(kind.rawValue).time")
            .profileRow()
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
