import NeYesemCore
import SwiftUI

/// Kitchen unit converter: household measures ↔ grams/ml for common ingredients, a quick
/// reference table for the chosen ingredient and an oven temperature table.
struct KitchenConverterView: View {
    @State private var ingredient = "un"
    @State private var amountText = "1"
    @State private var source: KitchenConverterUnit = .suBardagi
    @State private var target: KitchenConverterUnit = .gram
    @FocusState private var isAmountFocused: Bool

    private static let step = 0.5

    private var amount: Double? {
        let normalized = amountText
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite, value >= 0 else { return nil }
        return value
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                ingredientPicker
                converterBlock
                referenceTable
                ovenTable
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s10)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Ölçü Çevirici")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Tamam") { isAmountFocused = false }
            }
        }
        .accessibilityIdentifier("knowledge.converter")
    }

    // MARK: Ingredient

    private var ingredientPicker: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            SectionHeader(String(localized: "Malzeme"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s2) {
                    ForEach(KitchenConverter.commonIngredients, id: \.self) { name in
                        FolioWord(TextNormalizer.capitalizedTurkish(name), isSelected: name == ingredient) {
                            ingredient = name
                        }
                        .accessibilityIdentifier("converter.ingredient.\(Illustration.slug(name))")
                    }
                }
            }
        }
    }

    // MARK: Converter

    private var converterBlock: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            HStack(spacing: Space.s2) {
                Button { adjust(by: -Self.step) } label: { Image(systemName: "minus") }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Azalt")
                TextField("Miktar", text: $amountText)
                    .keyboardType(.decimalPad)
                    .focused($isAmountFocused)
                    .multilineTextAlignment(.center)
                    .typeStyle(.numeralM)
                    .foregroundStyle(Color.ink)
                    .folioField(isFocused: isAmountFocused)
                    .accessibilityLabel("Miktar")
                    .accessibilityIdentifier("converter.amount")
                Button { adjust(by: Self.step) } label: { Image(systemName: "plus") }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Artır")
            }

            HStack(spacing: Space.s2) {
                unitMenu(title: String(localized: "Birimden"), selection: $source, identifier: "converter.from")
                Button {
                    let previous = source
                    source = target
                    target = previous
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel("Birimleri değiştir")
                .accessibilityIdentifier("converter.swap")
                unitMenu(title: String(localized: "Birime"), selection: $target, identifier: "converter.to")
            }

            resultView
        }
    }

    private func unitMenu(title: String, selection: Binding<KitchenConverterUnit>, identifier: String) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(KitchenConverterUnit.allCases) { unit in
                    Text(unit.displayName.localizedKey).tag(unit)
                }
            }
        } label: {
            HStack(spacing: Space.s1) {
                Text(selection.wrappedValue.displayName.localizedKey)
                    .typeStyle(.body)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity)
            .folioField()
        }
        .accessibilityLabel(title)
        .accessibilityValue(selection.wrappedValue.displayName.localizedKey)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var resultView: some View {
        let name = TextNormalizer.capitalizedTurkish(ingredient)
        if let amount, let result = KitchenConverter.convert(amount, from: source, to: target, ingredient: ingredient) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Rule(.heavy)
                Text("\(KnowledgeFormat.number(amount)) \(source.displayName.localizedKey) \(name.lowercased(with: Locale(identifier: "tr_TR")))")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .padding(.top, Space.s2)
                Text("≈ \(KnowledgeFormat.number(result)) \(target.displayName.localizedKey)")
                    .typeStyle(.numeralL)
                    .foregroundStyle(Color.ink)
                    .countTransition(value: result)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("converter.result")
        } else {
            let message: String = amount == nil
                ? String(localized: "Geçerli bir miktar yaz.")
                : String(localized: "Bu dönüşüm için \(name) yoğunluğunu bilmiyoruz.")
            Text(verbatim: message)
                .typeStyle(.callout)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("converter.result")
        }
    }

    private func adjust(by delta: Double) {
        let next = max(0, (amount ?? 0) + delta)
        amountText = KnowledgeFormat.number(next)
    }

    // MARK: Reference

    private var referenceTable: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(localized: "Hızlı bakış"), variant: .headline, subtitle: TextNormalizer.capitalizedTurkish(ingredient))
            Grid(alignment: .leading, horizontalSpacing: Space.s3, verticalSpacing: Space.s3) {
                GridRow {
                    headerCell(String(localized: "Ölçü"))
                    headerCell(String(localized: "Hacim"))
                    headerCell(String(localized: "Ağırlık"))
                }
                Rule(.hair)
                ForEach(KitchenConverterUnit.householdMeasures) { unit in
                    GridRow {
                        Text("1 \(unit.displayName.localizedKey)")
                            .typeStyle(.body)
                            .foregroundStyle(Color.ink)
                        Text(verbatim: volumeText(unit))
                            .typeStyle(.numeralS)
                            .foregroundStyle(Color.inkSoft)
                        Text(verbatim: weightText(unit))
                            .typeStyle(.numeralS)
                            .foregroundStyle(Color.ink)
                    }
                    .accessibilityElement(children: .combine)
                    Rule(.hair)
                }
            }
        }
    }

    private func volumeText(_ unit: KitchenConverterUnit) -> String {
        unit.millilitres.map { "\(KnowledgeFormat.number($0)) ml" } ?? "—"
    }

    private func weightText(_ unit: KitchenConverterUnit) -> String {
        guard let grams = KitchenConverter.convert(1, from: unit, to: .gram, ingredient: ingredient) else { return "—" }
        return "≈ \(KnowledgeFormat.number(grams)) g"
    }

    private func headerCell(_ text: String) -> some View {
        Kicker(text)
    }

    // MARK: Oven

    private var ovenTable: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(localized: "Fırın dereceleri"))
            Text("Turbo: −20 °C")
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
            Grid(alignment: .leading, horizontalSpacing: Space.s3, verticalSpacing: Space.s3) {
                GridRow {
                    headerCell("°C")
                    headerCell(String(localized: "Turbo"))
                    headerCell("°F")
                    headerCell(String(localized: "Gaz"))
                    headerCell(String(localized: "Ne için?"))
                }
                Rule(.hair)
                ForEach(OvenTemperatures.table) { row in
                    GridRow {
                        Text(verbatim: "\(row.celsius)")
                            .typeStyle(.numeralM)
                            .foregroundStyle(Color.ink)
                        Text(verbatim: "\(row.fanCelsius)")
                            .typeStyle(.numeralS)
                            .foregroundStyle(Color.inkSoft)
                        Text(verbatim: "\(row.fahrenheit)")
                            .typeStyle(.numeralS)
                            .foregroundStyle(Color.inkSoft)
                        Text(row.gasMark)
                            .typeStyle(.numeralS)
                            .foregroundStyle(Color.ink)
                        Text(row.usage)
                            .typeStyle(.footnote)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.celsius) derece, turbo \(row.fanCelsius), \(row.fahrenheit) Fahrenheit, gaz \(row.gasMark), \(row.label): \(row.usage)")
                    Rule(.hair)
                }
            }
            Text("Gazlı fırın ayarları markaya göre biraz değişebilir; ilk denemede pişmeyi gözle kontrol et.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
