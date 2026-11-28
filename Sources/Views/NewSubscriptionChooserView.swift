import SwiftData
import SwiftUI

struct NewSubscriptionChooserView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appLanguage") private var appLanguage = "tr"

    var body: some View {
        NavigationStack {
            ZStack {
                AeroBackground()

                VStack {
                    Spacer()

                    HStack(spacing: 16) {
                        NavigationLink {
                            AddSubscriptionView(onDismissAll: { dismiss() })
                        } label: {
                            chooserCard(
                                icon: "square.and.pencil",
                                iconColor: Color(hex: 0xA855F7),
                                title: L10n.enterManuallyTitle,
                                subtitle: L10n.enterManuallySubtitle
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            PresetCatalogView(onDismissAll: { dismiss() })
                        } label: {
                            chooserCard(
                                icon: "square.grid.2x2",
                                iconColor: Color(hex: 0x007AFF),
                                title: L10n.chooseSubscriptionTitle,
                                subtitle: L10n.chooseSubscriptionSubtitle
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)

                    Spacer()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 32, height: 32)
                            .aeroGlass(in: Circle(), shadowOpacity: 0.14)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func chooserCard(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(iconColor)

            VStack(spacing: 4) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .opacity(0.8)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .aeroCard(verticalPadding: 16, horizontalPadding: 14)
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview {
    NewSubscriptionChooserView()
        .modelContainer(for: Subscription.self, inMemory: true)
        .preferredColorScheme(.dark)
}
