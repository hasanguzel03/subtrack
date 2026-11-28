import SwiftData
import SwiftUI

struct AddSubscriptionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("currencySymbol") private var currencySymbol = "₺"
    @AppStorage("reminderDaysBefore") private var globalReminderDays = 1

    var subscriptionToEdit: Subscription? = nil
    var prefilledData: ParsedSubscription? = nil
    var presetItem: ServiceCatalogItem? = nil
    var onDismissAll: (() -> Void)? = nil

    // Form fields
    @State private var name: String = ""
    @State private var iconName: String = BrandDirectory.defaultIconName
    @State private var colorHex: String = BrandDirectory.defaultColorHex
    @State private var priceText: String = ""
    @State private var billingCycle: String = BillingCycle.monthly.rawValue
    @State private var nextBillingDate: Date = .now
    @State private var isFreeTrial: Bool = false
    @State private var customReminderDays: Int? = nil
    @State private var hasLoadedInitialData: Bool = false
    @State private var hasManualIconSelection: Bool = false
    @State private var skipNextNameAutoMatch: Bool = false

    // Sheets
    @State private var showIconPicker: Bool = false
    @State private var showVoiceDictation: Bool = false
    @State private var shouldDismissAfterDictation: Bool = false

    private var isEditing: Bool { subscriptionToEdit != nil }

    private var reminderMenuOptions: [Int] {
        var options = [0, 1, 3, 7]
        if let custom = customReminderDays, !options.contains(custom) {
            options.append(custom)
            options.sort()
        }
        return options
    }

    var body: some View {
        ZStack {
            AeroBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    // 1. Header Row: Logo box (with color dot) + Subscription Name TextField
                    nameAndLogoRow

                    // 2. Price + Period Capsule Menu (Combined Single Row)
                    priceAndCycleRow

                    // 3. Preserved Date Picker + Quick Shortcuts Card
                    datePickerCard

                    // 4. Preserved Reminder Popup Menu Row
                    reminderMenuRow

                    // 5. Compact Free Trial Toggle
                    freeTrialRow

                    // 6. Price History (edit mode when > 1 record)
                    if let sub = subscriptionToEdit, sub.priceHistory.count > 1 {
                        priceHistorySection(records: sub.priceHistory)
                    }

                    // 7. Full-width Save Subscription Button
                    saveButton

                    // 8. Delete (edit mode)
                    if isEditing {
                        Button(role: .destructive) { delete() } label: {
                            Text(L10n.delete)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity)
                                .aeroCard(verticalPadding: 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showIconPicker) {
            IconColorPickerSheet(
                subscriptionName: Binding(
                    get: { name },
                    set: { newValue in
                        skipNextNameAutoMatch = true
                        name = newValue
                    }
                ),
                iconName: $iconName,
                colorHex: $colorHex,
                onManualSelection: {
                    hasManualIconSelection = true
                }
            )
            .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $showVoiceDictation, onDismiss: {
            if shouldDismissAfterDictation {
                shouldDismissAfterDictation = false
                dismissFlow()
            }
        }) {
            VoiceDictationView(
                onSaved: {
                    shouldDismissAfterDictation = true
                },
                onEdit: { parsed in
                    applyParsedSubscription(parsed)
                }
            )
        }
        .onChange(of: name) { _, newValue in
            guard hasLoadedInitialData else { return }
            if skipNextNameAutoMatch {
                skipNextNameAutoMatch = false
                return
            }
            guard !hasManualIconSelection else { return }

            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                withAnimation(.easeInOut(duration: 0.2)) {
                    iconName = BrandDirectory.defaultIconName
                    colorHex = BrandDirectory.defaultColorHex
                }
                return
            }

            if let matchedBrand = BrandDirectory.match(query: trimmed) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    iconName = matchedBrand.iconName
                    colorHex = matchedBrand.colorHex
                }
            }
        }
        .onAppear {
            guard !hasLoadedInitialData else { return }
            hasLoadedInitialData = true

            if let sub = subscriptionToEdit {
                skipNextNameAutoMatch = true
                name = sub.name
                iconName = sub.iconName
                colorHex = sub.colorHex
                priceText = L10n.formatPrice(sub.price)
                billingCycle = sub.billingCycle
                nextBillingDate = sub.nextBillingDate
                isFreeTrial = sub.isFreeTrial
                customReminderDays = sub.customReminderDays
                hasManualIconSelection = sub.iconName != BrandDirectory.defaultIconName ||
                    sub.colorHex.caseInsensitiveCompare(BrandDirectory.defaultColorHex) != .orderedSame
            } else if let prefilled = prefilledData {
                applyParsedSubscription(prefilled)
            } else if let preset = presetItem {
                applyCatalogItem(preset)
            }
        }
    }

    // MARK: - 1. Header Row (Logo Box + Name)

    private var nameAndLogoRow: some View {
        HStack(spacing: 12) {
            Button {
                showIconPicker = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    SubscriptionIconView(
                        iconName: iconName,
                        colorHex: colorHex,
                        font: .title3.weight(.semibold)
                    )
                    .frame(width: 34, height: 34)
                    .frame(width: 54, height: 54)
                    .aeroGlass(
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous),
                        glowColor: hasManualIconSelection ? Color(hex: colorHex) : nil,
                        glowRadius: 10
                    )

                    Circle()
                        .fill(Color(hex: colorHex))
                        .frame(width: 13, height: 13)
                        .overlay(
                            Circle()
                                .stroke(.white.opacity(0.9), lineWidth: 1.5)
                        )
                        .shadow(color: Color(hex: colorHex).opacity(0.6), radius: 4)
                        .offset(x: 2, y: 2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                TextField(L10n.namePlaceholder, text: $name)
                    .textInputAutocapitalization(.words)
                    .font(.body.weight(.medium))

                if !isEditing {
                    Button {
                        showVoiceDictation = true
                    } label: {
                        Image(systemName: "mic.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(hex: 0xA855F7))
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(minHeight: 28)
            .aeroCard(verticalPadding: 13, horizontalPadding: 14)
        }
    }

    // MARK: - 2. Price & Period Capsule Row

    private var priceAndCycleRow: some View {
        HStack(spacing: 8) {
            Text(currencySymbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField("0", text: $priceText)
                .keyboardType(.decimalPad)
                .font(.body.weight(.medium))

            Spacer(minLength: 4)

            Menu {
                ForEach(BillingCycle.allCases) { cycle in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            billingCycle = cycle.rawValue
                        }
                    } label: {
                        if billingCycle == cycle.rawValue {
                            Label(L10n.billingCycleName(for: cycle.rawValue), systemImage: "checkmark")
                        } else {
                            Text(L10n.billingCycleName(for: cycle.rawValue))
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(L10n.billingCycleName(for: billingCycle))
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.bold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .aeroGlass(
                    in: Capsule(),
                    tintColor: Color(hex: 0xA855F7),
                    tintOpacity: 0.24,
                    glowColor: Color(hex: 0xA855F7),
                    glowRadius: 6,
                    shadowOpacity: 0.14
                )
            }
            .buttonStyle(.plain)
        }
        .aeroCard(verticalPadding: 11, horizontalPadding: 14)
        .opacity(isFreeTrial ? 0.45 : 1)
    }

    // MARK: - 3. Preserved Date Card

    private var datePickerCard: some View {
        VStack(spacing: 10) {
            HStack {
                Text(isFreeTrial ? L10n.trialEndDate : L10n.nextBillingDate)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .animation(.easeInOut(duration: 0.2), value: isFreeTrial)

                Spacer()

                DatePicker(
                    "",
                    selection: $nextBillingDate,
                    displayedComponents: .date
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .environment(\.locale, L10n.locale)
            }

            HStack(spacing: 8) {
                quickDateButton(title: L10n.today, date: .now)
                quickDateButton(
                    title: L10n.oneWeekShort,
                    date: Calendar.current.date(byAdding: .weekOfYear, value: 1, to: .now)!
                )
                quickDateButton(
                    title: L10n.oneMonthShort,
                    date: Calendar.current.date(byAdding: .month, value: 1, to: .now)!
                )
            }
        }
        .aeroCard(verticalPadding: 12)
    }

    private func quickDateButton(title: String, date: Date) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                nextBillingDate = date
            }
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .aeroGlass(
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous),
                    shadowOpacity: 0.12
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4. Preserved Reminder Popup Menu

    private var reminderMenuRow: some View {
        Menu {
            Button {
                customReminderDays = nil
            } label: {
                if customReminderDays == nil {
                    Label(L10n.reminderDefaultLabel(days: globalReminderDays), systemImage: "checkmark")
                } else {
                    Text(L10n.reminderDefaultLabel(days: globalReminderDays))
                }
            }

            ForEach(reminderMenuOptions, id: \.self) { days in
                Button {
                    customReminderDays = days
                } label: {
                    if customReminderDays == days {
                        Label(L10n.reminderLabel(for: days), systemImage: "checkmark")
                    } else {
                        Text(L10n.reminderLabel(for: days))
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text(L10n.reminderLabel_field)
                    .font(.subheadline.weight(.medium))

                Spacer()

                Text(
                    customReminderDays.map { L10n.reminderLabel(for: $0) }
                        ?? L10n.reminderDefaultLabel(days: globalReminderDays)
                )
                .font(.subheadline.weight(.medium))
                .opacity(customReminderDays == nil ? 0.55 : 1)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .aeroCard(verticalPadding: 13)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 5. Compact Free Trial Row

    private var freeTrialRow: some View {
        HStack {
            Text(L10n.freeTrial)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isFreeTrial ? Color.orange : Color.secondary)

            Spacer()

            Toggle("", isOn: Binding(
                get: { isFreeTrial },
                set: { newValue in
                    withAnimation(.easeInOut(duration: 0.25)) {
                        isFreeTrial = newValue
                        if newValue && customReminderDays == nil {
                            customReminderDays = 1
                        }
                    }
                }
            ))
            .labelsHidden()
            .tint(.orange)
        }
        .aeroCard(
            verticalPadding: 10,
            horizontalPadding: 14,
            tintColor: isFreeTrial ? .orange : nil,
            tintOpacity: isFreeTrial ? 0.18 : 0,
            glowColor: isFreeTrial ? .orange : nil
        )
    }

    // MARK: - 7. Save Button

    private var saveButton: some View {
        let isDisabled = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return Button { save() } label: {
            Text(L10n.saveSubscription)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .aeroGlass(
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                    tintColor: Color(hex: 0xA855F7),
                    tintOpacity: isDisabled ? 0.30 : 0.78,
                    glowColor: isDisabled ? nil : Color(hex: 0xA855F7),
                    glowRadius: 14
                )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }

    // MARK: - Prefill Helpers

    private func applyCatalogItem(_ item: ServiceCatalogItem) {
        skipNextNameAutoMatch = true
        name = item.name
        iconName = item.iconName
        colorHex = item.colorHex
        billingCycle = item.defaultCycle

        let price = item.defaultPrice(for: currencySymbol)
        priceText = L10n.formatPrice(price)
    }

    private func applyParsedSubscription(_ parsed: ParsedSubscription) {
        if let parsedName = parsed.name {
            skipNextNameAutoMatch = true
            name = parsedName
        }
        iconName = parsed.iconName ?? BrandDirectory.defaultIconName
        colorHex = parsed.colorHex ?? BrandDirectory.defaultColorHex
        if let parsedPrice = parsed.price {
            priceText = L10n.formatPrice(parsedPrice)
        }
        billingCycle = parsed.billingCycle
        if let parsedDate = parsed.nextBillingDate {
            nextBillingDate = parsedDate
        }
        isFreeTrial = parsed.isFreeTrial
        if let parsedReminder = parsed.reminderDays {
            customReminderDays = parsedReminder
        } else if parsed.isFreeTrial && customReminderDays == nil {
            customReminderDays = 1
        }
    }

    // MARK: - Price History Section

    private struct PriceTransition: Identifiable {
        let id: UUID
        let date: Date
        let oldPrice: Double
        let newPrice: Double

        var percentChange: Int? {
            guard oldPrice > 0 else { return nil }
            return Int((((newPrice - oldPrice) / oldPrice) * 100).rounded())
        }
    }

    private func priceHistorySection(records: [PriceRecord]) -> some View {
        let sorted = records.sorted { $0.date < $1.date }
        let transitions: [PriceTransition] = Array(
            zip(sorted, sorted.dropFirst()).map { prev, curr in
                PriceTransition(id: curr.id, date: curr.date, oldPrice: prev.price, newPrice: curr.price)
            }.reversed()
        )

        return VStack(alignment: .leading, spacing: 6) {
            Text(L10n.priceHistory)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                ForEach(Array(transitions.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.date, format: .dateTime.day().month(.abbreviated).year().locale(L10n.locale))
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Text("\(currencySymbol)\(L10n.formatPrice(item.oldPrice)) → \(currencySymbol)\(L10n.formatPrice(item.newPrice))")
                                .font(.subheadline.weight(.medium))
                        }

                        Spacer()

                        if let pct = item.percentChange {
                            Text(L10n.percentageChange(pct))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(pct > 0 ? Color.red : (pct < 0 ? Color.green : Color.secondary))
                        }
                    }

                    if index < transitions.count - 1 {
                        Divider().opacity(0.3)
                    }
                }
            }
            .aeroCard(verticalPadding: 12)
        }
    }

    // MARK: - Actions

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let parsedPrice = parsePrice(priceText)
        let resolvedReminder: Int? = customReminderDays

        let targetSub: Subscription
        if let sub = subscriptionToEdit {
            let previousPrice = sub.price
            sub.name = trimmedName
            sub.price = parsedPrice
            sub.billingCycle = billingCycle
            sub.nextBillingDate = nextBillingDate
            sub.iconName = iconName
            sub.colorHex = colorHex
            sub.isFreeTrial = isFreeTrial
            sub.customReminderDays = resolvedReminder

            if abs(previousPrice - parsedPrice) > 0.0001 {
                if sub.priceHistory.isEmpty {
                    sub.priceHistory.append(PriceRecord(price: previousPrice, date: sub.createdAt))
                }
                sub.priceHistory.append(PriceRecord(price: parsedPrice, date: .now))
            }

            targetSub = sub
        } else {
            let initialHistory = [PriceRecord(price: parsedPrice, date: .now)]
            let newSub = Subscription(
                name: trimmedName,
                price: parsedPrice,
                billingCycle: billingCycle,
                nextBillingDate: nextBillingDate,
                iconName: iconName,
                colorHex: colorHex,
                isFreeTrial: isFreeTrial,
                customReminderDays: resolvedReminder,
                priceHistory: initialHistory
            )
            modelContext.insert(newSub)
            targetSub = newSub
        }

        try? modelContext.save()

        NotificationManager.shared.scheduleNotification(
            for: targetSub,
            defaultReminderDays: globalReminderDays,
            currencySymbol: currencySymbol
        )

        dismissFlow()
    }

    private func delete() {
        if let sub = subscriptionToEdit {
            NotificationManager.shared.cancelNotification(for: sub)
            modelContext.delete(sub)
            try? modelContext.save()
        }
        dismissFlow()
    }

    private func dismissFlow() {
        if let onDismissAll {
            onDismissAll()
        } else {
            dismiss()
        }
    }

    // MARK: - Price Helper

    private func parsePrice(_ text: String) -> Double {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .filter { $0.isNumber || $0 == "," || $0 == "." }

        guard !cleaned.isEmpty else { return 0 }

        let dotCount = cleaned.filter { $0 == "." }.count
        let commaCount = cleaned.filter { $0 == "," }.count

        let normalized: String
        if dotCount > 0 && commaCount > 0 {
            if let lastDot = cleaned.lastIndex(of: "."),
               let lastComma = cleaned.lastIndex(of: ",") {
                if lastComma > lastDot {
                    normalized = cleaned
                        .replacingOccurrences(of: ".", with: "")
                        .replacingOccurrences(of: ",", with: ".")
                } else {
                    normalized = cleaned.replacingOccurrences(of: ",", with: "")
                }
            } else {
                normalized = cleaned.replacingOccurrences(of: ",", with: ".")
            }
        } else {
            normalized = cleaned.replacingOccurrences(of: ",", with: ".")
        }

        return Double(normalized) ?? 0
    }
}

#Preview {
    AddSubscriptionView()
        .modelContainer(for: Subscription.self, inMemory: true)
        .preferredColorScheme(.dark)
}
