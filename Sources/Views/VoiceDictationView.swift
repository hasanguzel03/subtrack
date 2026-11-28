import SwiftData
import SwiftUI

struct VoiceDictationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appLanguage") private var appLanguage = "tr"
    @AppStorage("currencySymbol") private var defaultCurrencySymbol = "₺"
    @AppStorage("reminderDaysBefore") private var globalReminderDays = 1

    @StateObject private var speechManager = SpeechManager()
    @State private var isPulsing = false
    @State private var parsedPreview = ParsedSubscription()

    var onSaved: (() -> Void)? = nil
    let onEdit: (ParsedSubscription) -> Void

    init(
        onSaved: (() -> Void)? = nil,
        onEdit: @escaping (ParsedSubscription) -> Void
    ) {
        self.onSaved = onSaved
        self.onEdit = onEdit
    }

    private var hasTranscript: Bool {
        !speechManager.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var resolvedName: String {
        (parsedPreview.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSaveDirectly: Bool {
        hasTranscript && !resolvedName.isEmpty
    }

    private var activeCurrencySymbol: String {
        parsedPreview.currencySymbol ?? defaultCurrencySymbol
    }

    var body: some View {
        ZStack {
            // Soft blur + Aero translucent tint
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            (colorScheme == .dark
                ? Color(hex: 0x12071F).opacity(0.62)
                : Color(hex: 0xEDE5F8).opacity(0.68))
                .ignoresSafeArea()

            VStack(spacing: 16) {
                topBar

                // Upper section: Live transcript + Aero Mic button
                transcriptCard
                micControlButton

                Spacer(minLength: 4)

                // Lower section: Live Preview Card with 4 compact chips
                livePreviewCard

                // Bottom actions: Edit (pre-filled) & Save
                bottomActionButtons
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .presentationBackground(.clear)
        .onAppear {
            speechManager.requestPermissionsAndStart()
        }
        .onDisappear {
            speechManager.stopRecording()
        }
        .onChange(of: speechManager.isRecording) { _, recording in
            isPulsing = recording
        }
        .onChange(of: speechManager.transcript) { _, newValue in
            withAnimation(.easeInOut(duration: 0.18)) {
                parsedPreview = DictationSubscriptionParser.shared.parse(newValue)
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Text(L10n.dictate)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                speechManager.stopRecording()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .aeroGlass(in: Circle(), shadowOpacity: 0.14)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Upper Section (Live Transcript + Mic)

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let error = speechManager.errorMessage, !hasTranscript {
                HStack(spacing: 10) {
                    Image(systemName: "mic.slash")
                        .font(.title3)
                        .foregroundStyle(.secondary)

                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if hasTranscript {
                ScrollView(.vertical, showsIndicators: false) {
                    Text(speechManager.transcript)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 72, maxHeight: 120)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.dictationFormatHint)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    Text(L10n.dictationSampleSentence)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary.opacity(0.65))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            }
        }
        .aeroCard(verticalPadding: 16, horizontalPadding: 16)
    }

    private var micControlButton: some View {
        VStack(spacing: 8) {
            Button {
                toggleRecording()
            } label: {
                ZStack {
                    if speechManager.isRecording {
                        Circle()
                            .stroke(Color(hex: 0xA855F7).opacity(0.45), lineWidth: 2)
                            .frame(width: 80, height: 80)
                            .scaleEffect(isPulsing ? 1.25 : 1.0)
                            .opacity(isPulsing ? 0.0 : 0.85)
                            .animation(
                                .easeInOut(duration: 1.4).repeatForever(autoreverses: false),
                                value: isPulsing
                            )

                        Circle()
                            .fill(Color(hex: 0xA855F7).opacity(0.18))
                            .frame(width: 80, height: 80)
                            .scaleEffect(isPulsing ? 1.10 : 0.96)
                            .animation(
                                .easeInOut(duration: 1.1).repeatForever(autoreverses: true),
                                value: isPulsing
                            )
                    }

                    Image(systemName: speechManager.isRecording ? "stop.fill" : "mic.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(speechManager.isRecording ? .white : Color.primary)
                        .frame(width: 68, height: 68)
                        .aeroGlass(
                            in: Circle(),
                            tintColor: Color(hex: 0xA855F7),
                            tintOpacity: speechManager.isRecording ? 0.62 : 0.22,
                            glowColor: Color(hex: 0xA855F7),
                            glowRadius: speechManager.isRecording ? 16 : 8
                        )
                }
                .frame(width: 88, height: 88)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Text(speechManager.isRecording ? L10n.listening : L10n.dictate)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Lower Section (Live Preview Card with 4 Compact Chips)

    private var livePreviewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.dictationLivePreview)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    platformChip
                    amountChip
                }

                HStack(spacing: 8) {
                    dateChip
                    reminderChip
                }
            }
        }
        .aeroCard(verticalPadding: 14, horizontalPadding: 14)
    }

    private var platformChip: some View {
        let brandColor = Color(hex: parsedPreview.colorHex ?? BrandDirectory.defaultColorHex)
        return previewChip(
            label: L10n.dictationChipPlatform,
            value: resolvedName.isEmpty ? "—" : resolvedName,
            isActive: !resolvedName.isEmpty,
            accentColor: brandColor
        ) {
            SubscriptionIconView(
                iconName: parsedPreview.iconName ?? BrandDirectory.defaultIconName,
                colorHex: parsedPreview.colorHex ?? BrandDirectory.defaultColorHex,
                font: .subheadline.weight(.semibold)
            )
            .frame(width: 18, height: 18)
        }
    }

    private var amountChip: some View {
        let cycleText = L10n.billingCycleName(for: parsedPreview.billingCycle)
        let valueText: String
        if let price = parsedPreview.price {
            valueText = "\(L10n.formatPrice(price)) \(activeCurrencySymbol) / \(cycleText)"
        } else {
            valueText = "— / \(cycleText)"
        }

        return previewChip(
            label: L10n.dictationChipAmount,
            value: valueText,
            isActive: parsedPreview.price != nil,
            accentColor: Color(hex: 0xA855F7)
        ) {
            Image(systemName: "banknote")
                .font(.caption.weight(.semibold))
                .foregroundStyle(parsedPreview.price != nil ? Color(hex: 0xA855F7) : .secondary)
                .frame(width: 18, height: 18)
        }
    }

    private var dateChip: some View {
        let valueText: String
        if let date = parsedPreview.nextBillingDate {
            valueText = formattedPreviewDate(date)
        } else {
            valueText = "—"
        }

        return previewChip(
            label: L10n.dictationChipDate,
            value: valueText,
            isActive: parsedPreview.nextBillingDate != nil,
            accentColor: Color(hex: 0x007AFF)
        ) {
            Image(systemName: "calendar")
                .font(.caption.weight(.semibold))
                .foregroundStyle(parsedPreview.nextBillingDate != nil ? Color(hex: 0x007AFF) : .secondary)
                .frame(width: 18, height: 18)
        }
    }

    private var reminderChip: some View {
        let valueText: String
        if let days = parsedPreview.reminderDays {
            valueText = L10n.reminderLabel(for: days)
        } else {
            valueText = "—"
        }

        return previewChip(
            label: L10n.dictationChipReminder,
            value: valueText,
            isActive: parsedPreview.reminderDays != nil,
            accentColor: Color(hex: 0xF5C518)
        ) {
            Image(systemName: "bell")
                .font(.caption.weight(.semibold))
                .foregroundStyle(parsedPreview.reminderDays != nil ? Color(hex: 0xF5C518) : .secondary)
                .frame(width: 18, height: 18)
        }
    }

    private func previewChip<Icon: View>(
        label: String,
        value: String,
        isActive: Bool,
        accentColor: Color = Color(hex: 0xA855F7),
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        HStack(spacing: 8) {
            icon()

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(value)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isActive ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .aeroGlass(
            in: RoundedRectangle(cornerRadius: 12, style: .continuous),
            tintColor: isActive ? accentColor : nil,
            tintOpacity: isActive ? 0.22 : 0,
            glowColor: isActive ? accentColor : nil,
            glowRadius: 8,
            shadowOpacity: 0.14
        )
    }

    // MARK: - Bottom Action Buttons

    private var bottomActionButtons: some View {
        HStack(spacing: 12) {
            Button {
                editInForm()
            } label: {
                Label(L10n.editAction, systemImage: "pencil")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .aeroCard(verticalPadding: 14)
            }
            .buttonStyle(.plain)
            .disabled(!hasTranscript)
            .opacity(hasTranscript ? 1 : 0.45)

            Button {
                saveDirectly()
            } label: {
                Label(L10n.save, systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .aeroGlass(
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                        tintColor: Color(hex: 0xA855F7),
                        tintOpacity: canSaveDirectly ? 0.78 : 0.30,
                        glowColor: canSaveDirectly ? Color(hex: 0xA855F7) : nil,
                        glowRadius: 14
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSaveDirectly)
        }
    }

    // MARK: - Actions

    private func toggleRecording() {
        if speechManager.isRecording {
            speechManager.stopRecording()
        } else {
            speechManager.requestPermissionsAndStart()
        }
    }

    private func editInForm() {
        let finalText = speechManager.transcript
        speechManager.stopRecording()

        let finalParsed = DictationSubscriptionParser.shared.parse(finalText)
        onEdit(finalParsed)
        dismiss()
    }

    private func saveDirectly() {
        let finalText = speechManager.transcript
        speechManager.stopRecording()

        let finalParsed = DictationSubscriptionParser.shared.parse(finalText)
        let nameToSave = (finalParsed.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nameToSave.isEmpty else { return }

        let savedPrice = finalParsed.price ?? 0
        let newSub = Subscription(
            name: nameToSave,
            price: savedPrice,
            billingCycle: finalParsed.billingCycle,
            nextBillingDate: finalParsed.nextBillingDate ?? .now,
            iconName: finalParsed.iconName ?? BrandDirectory.defaultIconName,
            colorHex: finalParsed.colorHex ?? BrandDirectory.defaultColorHex,
            isFreeTrial: finalParsed.isFreeTrial,
            customReminderDays: finalParsed.reminderDays,
            priceHistory: [PriceRecord(price: savedPrice, date: .now)]
        )

        modelContext.insert(newSub)
        try? modelContext.save()

        NotificationManager.shared.scheduleNotification(
            for: newSub,
            defaultReminderDays: globalReminderDays,
            currencySymbol: finalParsed.currencySymbol ?? defaultCurrencySymbol
        )

        onSaved?()
        dismiss()
    }

    private func formattedPreviewDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        formatter.dateFormat = appLanguage == "tr" ? "d MMMM yyyy" : "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

#Preview {
    VoiceDictationView { _ in }
        .modelContainer(for: Subscription.self, inMemory: true)
        .preferredColorScheme(.dark)
}
