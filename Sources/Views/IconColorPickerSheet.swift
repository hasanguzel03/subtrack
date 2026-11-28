import SwiftUI

struct IconColorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appLanguage") private var appLanguage = "tr"

    @Binding var subscriptionName: String
    @Binding var iconName: String
    @Binding var colorHex: String
    var onManualSelection: () -> Void

    @State private var selectedTab: PickerTab = .brands
    @State private var letterInput: String = ""
    @State private var hasInitializedTab = false

    private enum PickerTab: CaseIterable, Identifiable {
        case brands
        case symbols
        case letter

        var id: Self { self }

        var title: String {
            switch self {
            case .brands: return L10n.iconTabBrands
            case .symbols: return L10n.iconTabSymbols
            case .letter: return L10n.iconTabLetter
            }
        }
    }

    private let symbolColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
    private let brandColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
    private let letterColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

    private static let quickLetters: [String] = [
        "A", "B", "C", "Ç", "D", "E", "F",
        "G", "H", "I", "İ", "K", "L", "M",
        "N", "O", "Ö", "P", "R", "S", "Ş",
        "T", "U", "Ü", "V", "Y", "Z", "+"
    ]

    private var suggestedInitials: [String] {
        let words = subscriptionName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
            .map { String($0) }

        var results: [String] = []
        if let firstChar = words.first?.first {
            results.append(String(firstChar).uppercased(with: Locale(identifier: "tr_TR")))
        }
        if words.count >= 2,
           let c1 = words[0].first,
           let c2 = words[1].first {
            let pair = "\(c1)\(c2)".uppercased(with: Locale(identifier: "tr_TR"))
            if !results.contains(pair) {
                results.append(pair)
            }
        }
        return results
    }

    var body: some View {
        ZStack {
            AeroBackground()

            VStack(spacing: 14) {
                headerRow
                horizontalColorPalette
                tabSelector

                ScrollView(.vertical, showsIndicators: false) {
                    switch selectedTab {
                    case .brands:
                        brandsGrid
                    case .symbols:
                        symbolsGrid
                    case .letter:
                        letterPickerSection
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .onAppear {
            guard !hasInitializedTab else { return }
            hasInitializedTab = true

            if let existingMonogram = BrandDirectory.monogramText(from: iconName) {
                selectedTab = .letter
                letterInput = existingMonogram
            } else {
                let firstChar = subscriptionName.trimmingCharacters(in: .whitespacesAndNewlines).first
                letterInput = firstChar.map { String($0).uppercased(with: Locale(identifier: "tr_TR")) } ?? "S"
            }
        }
    }

    // MARK: - Header & Preview

    private var headerRow: some View {
        HStack(spacing: 12) {
            SubscriptionIconView(
                iconName: iconName,
                colorHex: colorHex,
                font: .body.weight(.semibold)
            )
            .frame(width: 42, height: 42)
            .aeroGlass(
                in: RoundedRectangle(cornerRadius: 12, style: .continuous),
                glowColor: Color(hex: colorHex),
                glowRadius: 8
            )

            Text(L10n.iconPickerTitle)
                .font(.headline.weight(.semibold))

            Spacer()

            Button {
                dismiss()
            } label: {
                Text(L10n.done)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .aeroGlass(
                        in: Capsule(),
                        tintColor: Color(hex: 0xA855F7),
                        tintOpacity: 0.28,
                        glowColor: Color(hex: 0xA855F7),
                        glowRadius: 6,
                        shadowOpacity: 0.14
                    )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Top Single-Row Horizontal Color Dots

    private var horizontalColorPalette: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(BrandDirectory.colorPalette, id: \.self) { hex in
                    let isSelected = colorHex.caseInsensitiveCompare(hex) == .orderedSame
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            colorHex = hex
                            onManualSelection()
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 26, height: 26)
                                .shadow(
                                    color: Color(hex: hex).opacity(isSelected ? 0.65 : 0.25),
                                    radius: isSelected ? 7 : 3
                                )

                            if isSelected {
                                Circle()
                                    .stroke(.white.opacity(0.9), lineWidth: 2)
                                    .frame(width: 32, height: 32)
                            }
                        }
                        .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .aeroGlass(
            in: RoundedRectangle(cornerRadius: 15, style: .continuous),
            shadowOpacity: 0.15
        )
    }

    // MARK: - 3-Tab Segmented Picker (Glossy Aero Pills)

    private var tabSelector: some View {
        HStack(spacing: 4) {
            ForEach(PickerTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : .primary.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .modifier(
                            OptionalActiveTabGlassModifier(isSelected: isSelected)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .aeroGlass(in: Capsule(), shadowOpacity: 0.14)
    }

    // MARK: - Tab 1: Brands

    private var brandsGrid: some View {
        LazyVGrid(columns: brandColumns, spacing: 10) {
            ForEach(BrandDirectory.brands) { brand in
                let isSelected = iconName == brand.iconName && colorHex.caseInsensitiveCompare(brand.colorHex) == .orderedSame
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        iconName = brand.iconName
                        colorHex = brand.colorHex
                        onManualSelection()
                        if subscriptionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            subscriptionName = brand.name
                        }
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: brand.iconName)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color(hex: brand.colorHex))
                            .frame(height: 24)

                        Text(brand.name)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .aeroCard(
                        verticalPadding: 12,
                        horizontalPadding: 8,
                        tintColor: isSelected ? Color(hex: brand.colorHex) : nil,
                        tintOpacity: isSelected ? 0.24 : 0,
                        glowColor: isSelected ? Color(hex: brand.colorHex) : nil
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 16)
    }

    // MARK: - Tab 2: SF Symbols

    private var symbolsGrid: some View {
        LazyVGrid(columns: symbolColumns, spacing: 10) {
            ForEach(BrandDirectory.sfSymbols, id: \.self) { symbol in
                let isSelected = iconName == symbol
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        iconName = symbol
                        onManualSelection()
                    }
                } label: {
                    Image(systemName: symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color(hex: colorHex))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .aeroCard(
                            verticalPadding: 12,
                            horizontalPadding: 8,
                            tintColor: isSelected ? Color(hex: colorHex) : nil,
                            tintOpacity: isSelected ? 0.24 : 0,
                            glowColor: isSelected ? Color(hex: colorHex) : nil
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 16)
    }

    // MARK: - Tab 3: Letter Monogram

    private var letterPickerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.letterHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    TextField(L10n.letterInputPlaceholder, text: Binding(
                        get: { letterInput },
                        set: { newValue in
                            let filtered = String(newValue.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2))
                                .uppercased(with: Locale(identifier: "tr_TR"))
                            letterInput = filtered
                            if !filtered.isEmpty {
                                iconName = BrandDirectory.letterIconName(for: filtered)
                                onManualSelection()
                            }
                        }
                    ))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.headline.weight(.semibold))

                    if !suggestedInitials.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(suggestedInitials, id: \.self) { chars in
                                letterChip(chars)
                            }
                        }
                    }
                }
                .aeroCard(verticalPadding: 12, horizontalPadding: 14)
            }

            LazyVGrid(columns: letterColumns, spacing: 8) {
                ForEach(Self.quickLetters, id: \.self) { letter in
                    letterTile(letter)
                }
            }
            .padding(.horizontal, 4)
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    private func letterChip(_ chars: String) -> some View {
        let targetIcon = BrandDirectory.letterIconName(for: chars)
        let isSelected = iconName == targetIcon
        return Button {
            selectMonogram(chars)
        } label: {
            Text(chars)
                .font(.caption.weight(.bold))
                .foregroundStyle(isSelected ? .white : Color(hex: colorHex))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .aeroGlass(
                    in: Capsule(),
                    tintColor: isSelected ? Color(hex: colorHex) : nil,
                    tintOpacity: isSelected ? 0.72 : 0,
                    glowColor: isSelected ? Color(hex: colorHex) : nil,
                    glowRadius: 8,
                    shadowOpacity: 0.12
                )
        }
        .buttonStyle(.plain)
    }

    private func letterTile(_ letter: String) -> some View {
        let targetIcon = BrandDirectory.letterIconName(for: letter)
        let isSelected = iconName == targetIcon
        return Button {
            selectMonogram(letter)
        } label: {
            Text(letter)
                .font(.headline.weight(.bold))
                .foregroundStyle(isSelected ? .white : Color(hex: colorHex))
                .frame(maxWidth: .infinity, minHeight: 38)
                .aeroGlass(
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous),
                    tintColor: isSelected ? Color(hex: colorHex) : nil,
                    tintOpacity: isSelected ? 0.65 : 0,
                    glowColor: isSelected ? Color(hex: colorHex) : nil,
                    glowRadius: 9,
                    shadowOpacity: 0.14
                )
        }
        .buttonStyle(.plain)
    }

    private func selectMonogram(_ chars: String) {
        withAnimation(.easeInOut(duration: 0.18)) {
            letterInput = chars
            iconName = BrandDirectory.letterIconName(for: chars)
            onManualSelection()
        }
    }
}

private struct OptionalActiveTabGlassModifier: ViewModifier {
    let isSelected: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isSelected {
            content.aeroGlass(
                in: Capsule(),
                tintColor: Color(hex: 0xA855F7),
                tintOpacity: 0.65,
                glowColor: Color(hex: 0xA855F7),
                glowRadius: 8,
                shadowOpacity: 0.14
            )
        } else {
            content
        }
    }
}
