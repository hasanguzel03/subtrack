import SwiftUI

// MARK: - Brand Directory & Visual Presets

struct BrandEntry: Identifiable, Hashable, Sendable {
    let name: String
    let iconName: String
    let colorHex: String
    let aliases: [String]

    var id: String { name }
}

enum BrandDirectory {
    static let defaultIconName = "creditcard"
    static let defaultColorHex = "#A855F7"
    static let letterPrefix = "letter:"

    static let colorPalette: [String] = [
        "#A855F7", // Purple
        "#E50914", // Red
        "#1DB954", // Green
        "#007AFF", // Blue
        "#F27A1A", // Trendyol Orange
        "#D97757", // Claude Terracotta
        "#00A8E1", // Amazon Cyan
        "#10A37F", // OpenAI Emerald
        "#00C4CC", // Teal
        "#EC4899", // Pink
        "#F5C518", // Amber
        "#5865F2"  // Indigo
    ]

    static let brands: [BrandEntry] = {
        let catalogEntries = serviceCatalog.map { item in
            BrandEntry(
                name: item.name,
                iconName: item.iconName,
                colorHex: item.colorHex,
                aliases: catalogAliases(for: item.name)
            )
        }

        let extraBrands: [BrandEntry] = [
            BrandEntry(name: "Trendyol Plus",       iconName: "bag.fill",                  colorHex: "#F27A1A", aliases: ["trendyol", "trendyol plus"]),
            BrandEntry(name: "Hepsiburada Premium", iconName: "shippingbox.fill",          colorHex: "#F27A1A", aliases: ["hepsiburada", "hepsi burada"]),
            BrandEntry(name: "Google One",          iconName: "cloud.fill",                colorHex: "#4285F4", aliases: ["google one", "google drive"]),
            BrandEntry(name: "Microsoft 365",       iconName: "square.grid.2x2.fill",      colorHex: "#0078D4", aliases: ["microsoft", "office", "office 365", "onedrive"]),
            BrandEntry(name: "Discord Nitro",       iconName: "bubble.left.and.bubble.right.fill", colorHex: "#5865F2", aliases: ["discord", "nitro"]),
            BrandEntry(name: "Twitch",              iconName: "video.fill",                colorHex: "#9146FF", aliases: ["twitch"]),
            BrandEntry(name: "Apple TV+",           iconName: "appletv.fill",              colorHex: "#64748B", aliases: ["apple tv"]),
            BrandEntry(name: "Apple One",           iconName: "applelogo",                 colorHex: "#64748B", aliases: ["apple one"]),
            BrandEntry(name: "Canva Pro",           iconName: "wand.and.stars",            colorHex: "#00C4CC", aliases: ["canva"]),
            BrandEntry(name: "Adobe Creative Cloud",iconName: "paintbrush.fill",           colorHex: "#E50914", aliases: ["adobe", "photoshop", "creative cloud"]),
            BrandEntry(name: "Duolingo Super",      iconName: "book.closed.fill",          colorHex: "#58CC02", aliases: ["duolingo"]),
            BrandEntry(name: "Notion",              iconName: "doc.text.fill",             colorHex: "#64748B", aliases: ["notion"]),
            BrandEntry(name: "Figma",               iconName: "pencil.and.ruler.fill",     colorHex: "#EC4899", aliases: ["figma"]),
            BrandEntry(name: "GitHub",              iconName: "chevron.left.forwardslash.chevron.right", colorHex: "#6366F1", aliases: ["github", "copilot"])
        ]

        return catalogEntries + extraBrands
    }()

    static let sfSymbols: [String] = [
        "creditcard", "tv", "film", "music.note",
        "headphones", "play.rectangle", "gamecontroller", "icloud",
        "sparkles", "sparkle", "sun.max", "star",
        "bag.fill", "cart.fill", "shippingbox", "gift.fill",
        "bolt.fill", "flame.fill", "car.fill", "house.fill",
        "book.fill", "graduationcap.fill", "dumbbell.fill", "heart.fill",
        "shield.fill", "phone.fill", "wifi", "globe",
        "newspaper.fill", "camera.fill", "paintbrush.fill", "briefcase.fill"
    ]

    static func letterIconName(for rawLetter: String) -> String {
        let cleaned = rawLetter.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = String(cleaned.prefix(2)).uppercased(with: Locale(identifier: "tr_TR"))
        return "\(letterPrefix)\(prefix.isEmpty ? "S" : prefix)"
    }

    static func monogramText(from iconName: String) -> String? {
        guard iconName.hasPrefix(letterPrefix) else { return nil }
        let raw = String(iconName.dropFirst(letterPrefix.count))
        return raw.isEmpty ? "S" : raw
    }

    static func match(query: String) -> BrandEntry? {
        let normalizedQuery = normalize(query)
        guard normalizedQuery.count >= 2 else { return nil }

        // Pass 1: Exact name or alias match
        for brand in brands {
            if normalize(brand.name) == normalizedQuery {
                return brand
            }
            if brand.aliases.contains(where: { normalize($0) == normalizedQuery }) {
                return brand
            }
        }

        // Pass 2: Contains / word-boundary match (longest alias/name first)
        let sortedBySpecificity = brands.sorted { $0.name.count > $1.name.count }
        for brand in sortedBySpecificity {
            let candidates = [brand.name] + brand.aliases
            for candidate in candidates {
                let normCandidate = normalize(candidate)
                guard normCandidate.count >= 4 else { continue }
                if normalizedQuery.contains(normCandidate) ||
                    (normalizedQuery.count >= 4 && normCandidate.hasPrefix(normalizedQuery)) {
                    return brand
                }
            }
        }

        // Pass 3: Fuzzy Levenshtein distance match for dictation typos (e.g. "Spotfy", "Netflx")
        var bestMatch: (brand: BrandEntry, distance: Int)?
        for brand in brands {
            let candidates = [brand.name] + brand.aliases
            for candidate in candidates {
                let normCandidate = normalize(candidate)
                let threshold = normCandidate.count >= 7 ? 2 : (normCandidate.count >= 4 ? 1 : 0)
                guard threshold > 0,
                      abs(normCandidate.count - normalizedQuery.count) <= threshold else {
                    continue
                }
                let distance = levenshtein(normalizedQuery, normCandidate)
                if distance <= threshold {
                    if bestMatch == nil || distance < bestMatch!.distance {
                        bestMatch = (brand, distance)
                    }
                }
            }
        }

        return bestMatch?.brand
    }

    private static func catalogAliases(for name: String) -> [String] {
        switch name {
        case "YouTube Premium": return ["youtube", "yt premium"]
        case "iCloud+": return ["icloud"]
        case "ChatGPT Plus": return ["chatgpt", "openai"]
        case "Disney+": return ["disney", "disney plus"]
        case "Xbox Game Pass": return ["xbox", "game pass"]
        case "PlayStation Plus": return ["playstation", "ps plus"]
        case "Amazon Prime": return ["amazon", "prime"]
        default: return []
        }
    }

    static func normalize(_ input: String) -> String {
        input
            .lowercased(with: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "+", with: " plus")
            .replacingOccurrences(of: "'", with: " ")
            .replacingOccurrences(of: "’", with: " ")
            .folding(options: [.diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }

        var previous = Array(0...b.count)
        for (i, ca) in a.enumerated() {
            var current = [i + 1] + Array(repeating: 0, count: b.count)
            for (j, cb) in b.enumerated() {
                let cost = ca == cb ? 0 : 1
                current[j + 1] = min(
                    previous[j + 1] + 1,
                    current[j] + 1,
                    previous[j] + cost
                )
            }
            previous = current
        }
        return previous[b.count]
    }
}

// MARK: - Reusable Subscription Icon / Monogram View

struct SubscriptionIconView: View {
    let iconName: String
    let colorHex: String
    var font: Font = .body.weight(.semibold)
    var overrideColor: Color? = nil

    private var resolvedColor: Color {
        overrideColor ?? Color(hex: colorHex)
    }

    var body: some View {
        if let monogram = BrandDirectory.monogramText(from: iconName) {
            Text(monogram)
                .font(font)
                .foregroundStyle(resolvedColor)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        } else {
            Image(systemName: iconName)
                .font(font)
                .foregroundStyle(resolvedColor)
        }
    }
}
