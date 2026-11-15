import Foundation
import SwiftData
import SwiftUI

@Model
final class CookingPost {
    var id: UUID
    var authorId: String
    var authorName: String
    var title: String
    var caption: String
    var tag: String
    var cookingTime: String
    @Attribute(.externalStorage) var photoData: Data?
    var photoURL: String?
    var placeholderEmoji: String
    var accentHex: String
    var likeCount: Int
    var isLiked: Bool
    var shareCount: Int
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \CookingComment.post)
    var comments: [CookingComment]

    init(
        id: UUID = UUID(),
        authorId: String = "",
        authorName: String,
        title: String,
        caption: String,
        tag: String = "Dinner",
        cookingTime: String = "",
        photoData: Data? = nil,
        photoURL: String? = nil,
        placeholderEmoji: String = "🍲",
        accentHex: String = "#10B981",
        likeCount: Int = 0,
        isLiked: Bool = false,
        shareCount: Int = 0,
        createdAt: Date = Date(),
        comments: [CookingComment] = []
    ) {
        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.title = title
        self.caption = caption
        self.tag = tag
        self.cookingTime = cookingTime
        self.photoData = photoData
        self.photoURL = photoURL
        self.placeholderEmoji = placeholderEmoji
        self.accentHex = accentHex
        self.likeCount = likeCount
        self.isLiked = isLiked
        self.shareCount = shareCount
        self.createdAt = createdAt
        self.comments = comments
    }

    var sortedComments: [CookingComment] {
        comments.sorted { $0.createdAt < $1.createdAt }
    }

    var shareText: String {
        var parts = ["🍽️ \(title) — by \(authorName) on Sprout"]
        if !cookingTime.isEmpty {
            parts.append("⏱ \(cookingTime) • \(tag)")
        }
        if !caption.isEmpty {
            parts.append(caption)
        }
        return parts.joined(separator: "\n")
    }
}

@Model
final class CookingComment {
    var id: UUID
    var authorName: String
    var text: String
    var createdAt: Date
    var post: CookingPost?

    init(
        id: UUID = UUID(),
        authorName: String,
        text: String,
        createdAt: Date = Date(),
        post: CookingPost? = nil
    ) {
        self.id = id
        self.authorName = authorName
        self.text = text
        self.createdAt = createdAt
        self.post = post
    }
}

enum CookingCategory: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case breakfast = "Breakfast"
    case tiffin = "Tiffin"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snacks = "Snacks"
    case sweets = "Sweets"

    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .all: return "✨"
        case .breakfast: return "🥞"
        case .tiffin: return "🥡"
        case .lunch: return "🍛"
        case .dinner: return "🍲"
        case .snacks: return "🫖"
        case .sweets: return "🍮"
        }
    }
}
