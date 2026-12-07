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
            VStack(alignment: .leading, spacing: 24) {
                ingredientPicker
                converterCard
                referenceTable
                ovenTable
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 36)
        }
        .scrollDismissesKeyboard(.interactively)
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
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Malzeme", symbol: "basket.fill", tint: .olive)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(KitchenConverter.commonIngredients, id: \.self) { name in
                        let isSelected = name == ingredient
                        Button {
                            ingredient = name
                        } label: {
                            Text(TextNormalizer.capitalizedTurkish(name))
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(isSelected ? Color.white : Color.ink)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(isSelected ? Color.olive : Color.olive.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityIdentifier("converter.ingredient.\(Illustration.slug(name))")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
            }
            .padding(.horizontal, -20)
        }
    }

    // MARK: Converter

    private var converterCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                stepButton(symbol: "minus", label: "Azalt") { adjust(by: -Self.step) }
                TextField("Miktar", text: $amountText)
                    .keyboardType(.decimalPad)
                    .focused($isAmountFocused)
                    .multilineTextAlignment(.center)
                    .font(.rounded(.title2, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.well, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityLabel("Miktar")
                    .accessibilityIdentifier("converter.amount")
                stepButton(symbol: "plus", label: "Artır") { adjust(by: Self.step) }
            }

            HStack(spacing: 8) {
                unitMenu(title: "Birimden", selection: $source, identifier: "converter.from")
                Button {
                    let previous = source
                    source = target
                    target = previous
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.tomato)
                        .frame(width: 44, height: 44)
                        .background(Color.tomato.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Birimleri değiştir")
                .accessibilityIdentifier("converter.swap")
                unitMenu(title: "Birime", selection: $target, identifier: "converter.to")
            }

            resultView
        }
        .padding(18)
        .cardSurface()
    }

    private func stepButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.tomato)
                .frame(width: 48, height: 48)
                .background(Color.tomato.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func unitMenu(title: String, selection: Binding<KitchenConverterUnit>, identifier: String) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(KitchenConverterUnit.allCases) { unit in
                    Text(unit.displayName).tag(unit)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selection.wrappedValue.displayName)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color.well, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .accessibilityLabel(title)
        .accessibilityValue(selection.wrappedValue.displayName)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var resultView: some View {
        let name = TextNormalizer.capitalizedTurkish(ingredient)
        if let amount, let result = KitchenConverter.convert(amount, from: source, to: target, ingredient: ingredient) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(KnowledgeFormat.number(amount)) \(source.displayName) \(name.lowercased(with: Locale(identifier: "tr_TR")))")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                Text("≈ \(KnowledgeFormat.number(result)) \(target.displayName)")
                    .font(.display(32))
                    .foregroundStyle(Color.tomato)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: result)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.tomato.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("converter.result")
        } else {
            let message: String = amount == nil
                ? "Geçerli bir miktar yaz."
                : "Bu dönüşüm için \(name) yoğunluğunu bilmiyoruz."
            Label(message, systemImage: "exclamationmark.circle")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .accessibilityIdentifier("converter.result")
        }
    }

    private func adjust(by delta: Double) {
        let next = max(0, (amount ?? 0) + delta)
        amountText = KnowledgeFormat.number(next)
    }

    // MARK: Reference

    private var referenceTable: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Hızlı bakış", trailing: TextNormalizer.capitalizedTurkish(ingredient),
                           symbol: "tablecells.fill", tint: .saffron)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    headerCell("Ölçü")
                    headerCell("Hacim")
                    headerCell("Ağırlık")
                }
                Divider().overlay(Color.rule)
                ForEach(KitchenConverterUnit.householdMeasures) { unit in
                    GridRow {
                        Text("1 \(unit.displayName)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ink)
                        Text(volumeText(unit))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Color.inkSoft)
                        Text(weightText(unit))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Color.inkSoft)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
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
        Text(text)
            .font(.eyebrow)
            .foregroundStyle(Color.inkSoft)
    }

    // MARK: Oven

    private var ovenTable: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Fırın dereceleri", trailing: "Turbo: −20 °C", symbol: "flame.fill", tint: .tomato)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    headerCell("°C")
                    headerCell("Turbo")
                    headerCell("°F")
                    headerCell("Gaz")
                    headerCell("Ne için?")
                }
                Divider().overlay(Color.rule)
                ForEach(OvenTemperatures.table) { row in
                    GridRow {
                        Text("\(row.celsius)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.ink)
                        Text("\(row.fanCelsius)")
                            .font(.subheadline)
                            .foregroundStyle(Color.inkSoft)
                        Text("\(row.fahrenheit)")
                            .font(.subheadline)
                            .foregroundStyle(Color.inkSoft)
                        Text(row.gasMark)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.tomato)
                        Text(row.usage)
                            .font(.footnote)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .monospacedDigit()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.celsius) derece, turbo \(row.fanCelsius), \(row.fahrenheit) Fahrenheit, gaz \(row.gasMark), \(row.label): \(row.usage)")
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
            Text("Gazlı fırın ayarları markaya göre biraz değişebilir; ilk denemede pişmeyi gözle kontrol et.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
        }
    }
}
