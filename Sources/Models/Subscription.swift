import Foundation
import SwiftData

enum BillingCycle: String, CaseIterable, Identifiable, Sendable {
    case monthly
    case yearly
    case weekly
    case quarterly

    var id: String { rawValue }

    init(stored: String) {
        self = BillingCycle(rawValue: stored) ?? .monthly
    }

    func monthlyEquivalent(price: Double) -> Double {
        switch self {
        case .weekly: return (price * 52.0) / 12.0
        case .monthly: return price
        case .quarterly: return price / 3.0
        case .yearly: return price / 12.0
        }
    }

    func yearlyEquivalent(price: Double) -> Double {
        switch self {
        case .weekly: return price * 52.0
        case .monthly: return price * 12.0
        case .quarterly: return price * 4.0
        case .yearly: return price
        }
    }

    func nextDate(after date: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: date)
        case .monthly:
            return calendar.date(byAdding: .month, value: 1, to: date)
        case .quarterly:
            return calendar.date(byAdding: .month, value: 3, to: date)
        case .yearly:
            return calendar.date(byAdding: .year, value: 1, to: date)
        }
    }
}

struct PriceRecord: Codable, Identifiable, Hashable {
    var id: UUID
    var price: Double
    var date: Date

    init(id: UUID = UUID(), price: Double, date: Date = .now) {
        self.id = id
        self.price = price
        self.date = date
    }
}

@Model
final class Subscription {
    var id: UUID
    var name: String
    var price: Double
    var billingCycle: String   // "monthly" or "yearly"
    var nextBillingDate: Date
    var createdAt: Date
    var iconName: String = "creditcard"
    var colorHex: String = "#A855F7"
    var isFreeTrial: Bool = false
    var isActive: Bool = true
    var customReminderDays: Int?
    var priceHistory: [PriceRecord] = []

    init(
        id: UUID = UUID(),
        name: String = "",
        price: Double = 0,
        billingCycle: String = "monthly",
        nextBillingDate: Date = .now,
        createdAt: Date = .now,
        iconName: String = "creditcard",
        colorHex: String = "#A855F7",
        isFreeTrial: Bool = false,
        isActive: Bool = true,
        customReminderDays: Int? = nil,
        priceHistory: [PriceRecord] = []
    ) {
        self.id = id
        self.name = name
        self.price = price
        self.billingCycle = billingCycle
        self.nextBillingDate = nextBillingDate
        self.createdAt = createdAt
        self.iconName = iconName
        self.colorHex = colorHex
        self.isFreeTrial = isFreeTrial
        self.isActive = isActive
        self.customReminderDays = customReminderDays
        self.priceHistory = priceHistory
    }
}
