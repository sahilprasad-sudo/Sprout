import Foundation
import SwiftData
import SwiftUI

// MARK: - SwiftData Persistent Models

@Model
final class PantryList {
    var id: UUID
    var name: String
    var icon: String
    var accentHex: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \GroceryItem.list)
    var items: [GroceryItem]

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "basket.fill",
        accentHex: String = "#10B981",
        createdAt: Date = Date(),
        items: [GroceryItem] = []
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.accentHex = accentHex
        self.createdAt = createdAt
        self.items = items
    }
}

@Model
final class GroceryItem {
    var id: UUID
    var name: String
    var subtitle: String
    var unitNote: String
    var emoji: String
    var category: String
    var accentHex: String
    var quantity: Int
    var isChecked: Bool
    var isPantryStaple: Bool
    var isRunningLow: Bool
    var createdAt: Date
    var list: PantryList?

    init(
        id: UUID = UUID(),
        name: String,
        subtitle: String,
        unitNote: String = "1 pack",
        emoji: String,
        category: String = "Pantry",
        accentHex: String = "#10B981",
        quantity: Int = 1,
        isChecked: Bool = false,
        isPantryStaple: Bool = false,
        isRunningLow: Bool = false,
        createdAt: Date = Date(),
        list: PantryList? = nil
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.unitNote = unitNote
        self.emoji = emoji
        self.category = category
        self.accentHex = accentHex
        self.quantity = quantity
        self.isChecked = isChecked
        self.isPantryStaple = isPantryStaple
        self.isRunningLow = isRunningLow
        self.createdAt = createdAt
        self.list = list
    }
}

@Model
final class StoredChatMessage {
    var id: UUID
    var isUser: Bool
    var text: String
    var suggestedItemsData: Data?
    var timestamp: Date
    var providerUsed: String?

    init(
        id: UUID = UUID(),
        isUser: Bool,
        text: String,
        suggestedItems: [SuggestedItemDTO] = [],
        timestamp: Date = Date(),
        providerUsed: String? = nil
    ) {
        self.id = id
        self.isUser = isUser
        self.text = text
        self.suggestedItemsData = try? JSONEncoder().encode(suggestedItems)
        self.timestamp = timestamp
        self.providerUsed = providerUsed
    }

    var suggestedItems: [SuggestedItemDTO] {
        guard let data = suggestedItemsData else { return [] }
        return (try? JSONDecoder().decode([SuggestedItemDTO].self, from: data)) ?? []
    }
}

// MARK: - Sendable DTOs & UI Structs

struct SuggestedItemDTO: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    let name: String
    let subtitle: String
    let unitNote: String
    let emoji: String
    let category: String
    let accentHex: String

    init(
        id: UUID = UUID(),
        name: String,
        subtitle: String,
        unitNote: String = "1 pack",
        emoji: String,
        category: String = "Pantry",
        accentHex: String = "#10B981"
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.unitNote = unitNote
        self.emoji = emoji
        self.category = category
        self.accentHex = accentHex
    }
}

struct AIRecipeSuggestionDTO: Codable, Sendable {
    let name: String
    let subtitle: String
    let unitNote: String?
    let emoji: String
    let category: String
    let accentHex: String?
}

struct AIResponsePayload: Codable, Sendable {
    let message: String
    let items: [AIRecipeSuggestionDTO]
}

struct TrendingPrompt: Identifiable, Sendable {
    let id = UUID()
    let icon: String
    let title: String
    let prompt: String
}

struct ListTemplate: Identifiable, Sendable {
    let id = UUID()
    let name: String
    let icon: String
    let accentHex: String
    let items: [SuggestedItemDTO]
}

enum DietaryPreference: String, CaseIterable, Identifiable, Sendable {
    case all = "Everything"
    case vegetarian = "Pure Veg"
    case jain = "Jain"
    case eggetarian = "Eggetarian"
    case highProtein = "High-Protein"

    var id: String { rawValue }

    var aiPromptNote: String {
        switch self {
        case .all:
            return "No dietary restrictions (include veg, dairy, eggs/non-veg if asked)."
        case .vegetarian:
            return "Strictly Pure Vegetarian (no meat, fish, or eggs)."
        case .jain:
            return "Strictly Jain (no meat, eggs, onion, garlic, or root vegetables)."
        case .eggetarian:
            return "Vegetarian plus eggs (no meat or fish)."
        case .highProtein:
            return "Focus on high-protein Indian staples (paneer, dal, soya, chana, curd)."
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 16, 185, 129)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
