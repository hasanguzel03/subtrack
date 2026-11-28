import SwiftData
import SwiftUI

struct PresetCatalogView: View {
    @AppStorage("currencySymbol") private var currencySymbol = "₺"
    @AppStorage("appLanguage") private var appLanguage = "tr"

    var onDismissAll: (() -> Void)? = nil

    @State private var searchText: String = ""

    private let columns: [GridItem] = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var filteredServices: [ServiceCatalogItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return serviceCatalog }
        return serviceCatalog.filter {
            $0.name.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ZStack {
            AeroBackground()

            VStack(spacing: 10) {
                searchBar
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView(.vertical, showsIndicators: false) {
                    if filteredServices.isEmpty {
                        emptySearchState
                            .padding(.horizontal, 20)
                            .padding(.top, 10)
                    } else {
                        catalogGrid
                            .padding(.horizontal, 20)
                            .padding(.top, 2)
                            .padding(.bottom, 24)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .navigationTitle(L10n.chooseSubscriptionTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextField(L10n.searchServicesPlaceholder, text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .aeroCard(verticalPadding: 12, horizontalPadding: 14)
    }

    // MARK: - Catalog Grid

    private var catalogGrid: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(filteredServices) { item in
                NavigationLink {
                    AddSubscriptionView(
                        presetItem: item,
                        onDismissAll: onDismissAll
                    )
                } label: {
                    catalogCard(for: item)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func catalogCard(for item: ServiceCatalogItem) -> some View {
        VStack(spacing: 10) {
            Image(systemName: item.iconName)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color(hex: item.colorHex))
                .frame(height: 28)

            VStack(spacing: 3) {
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(estimatedPriceText(for: item))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .opacity(0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity)
        .aeroCard(verticalPadding: 16, horizontalPadding: 12)
    }

    private var emptySearchState: some View {
        Text(L10n.noServicesFound)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .aeroCard(verticalPadding: 20)
    }

    // MARK: - Formatting

    private func estimatedPriceText(for item: ServiceCatalogItem) -> String {
        let price = item.defaultPrice(for: currencySymbol)
        let amount = L10n.formatPrice(price)
        return item.defaultCycle == "yearly"
            ? L10n.amountYearly(amount, currencySymbol)
            : L10n.amountMonthly(amount, currencySymbol)
    }
}

#Preview {
    NavigationStack {
        PresetCatalogView()
    }
    .modelContainer(for: Subscription.self, inMemory: true)
    .preferredColorScheme(.dark)
}
