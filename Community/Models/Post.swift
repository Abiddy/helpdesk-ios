//
//  Post.swift
//  Helpdecks
//

import Foundation
import SwiftData
import SwiftUI

/// Whether the author is asking (`get` / Ask) or offering (`give` / Offer).
/// Raw values stay `get`/`give` for existing Firestore documents.
enum HelpPostKind: String, Codable, CaseIterable, Identifiable {
    case get = "get"
    case give = "give"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .get: return "ASK"
        case .give: return "OFFER"
        }
    }

    var displayLabel: String {
        switch self {
        case .get: return "Ask"
        case .give: return "Offer"
        }
    }

    var iconSystemName: String {
        switch self {
        case .get: return "hand.raised.fill"
        case .give: return "handshake"
        }
    }

    /// Ask = warm yellow; Offer = pink (highlighted pills).
    var badgeForegroundColor: Color {
        switch self {
        case .get:
            return Theme.amberInk
        case .give:
            return Theme.pinkInk
        }
    }

    var badgeBackgroundColor: Color {
        switch self {
        case .get:
            return Theme.amberTint
        case .give:
            return Theme.pinkTint
        }
    }

    var badgeBorderColor: Color {
        switch self {
        case .get:
            return Theme.amberInk.opacity(0.35)
        case .give:
            return Theme.pinkInk.opacity(0.35)
        }
    }
}

/// A group a profile-owned post is linked to (it appears in that group's feed).
struct LinkedCircle: Hashable, Codable {
    let id: String
    let name: String
}

@Model
final class Post {
    @Attribute(.unique) var id: String
    /// Legacy shim: first linked group (or empty for profile-only posts), kept so
    /// older app versions still see new posts in their primary group.
    var circleId: String
    var circleName: String
    /// Groups this profile-owned post is linked to. Empty = profile-only post.
    var linkedCircleIds: [String] = []
    var linkedCircleNames: [String] = []
    var authorId: String
    var authorName: String
    var authorUsername: String?
    var authorProfilePic: String?
    /// `HelpPostKind` raw value (`get` / `give`).
    var helpKind: String
    var title: String
    var body: String
    /// Legacy single image (older clients / first of `imageURLs`).
    var imageURL: String?
    /// Multi-image posts. Prefer this over `imageURL` when non-empty.
    var imageURLs: [String] = []
    var likes: [String]
    /// User IDs who boosted this Ask — lifts it in feed ranking.
    var boosts: [String]
    var commentCount: Int
    var shareCount: Int
    var timestamp: Date
    /// Shared across copies when the same compose is posted to multiple groups.
    var shareId: String?
    /// Admin-hidden posts stay in Firestore but are omitted from member feeds.
    var isHidden: Bool
    /// Extra group labels merged onto one card in home / explore / profile feeds (in-memory).
    var siblingCircleNames: [String]
    /// Other Firestore post ids that belong to the same multi-group compose (for delete-all).
    var siblingPostIds: [String]

    init(
        id: String = UUID().uuidString,
        circleId: String,
        circleName: String,
        authorId: String,
        authorName: String,
        authorUsername: String? = nil,
        authorProfilePic: String? = nil,
        helpKind: String = HelpPostKind.get.rawValue,
        title: String,
        body: String,
        imageURL: String? = nil,
        imageURLs: [String] = [],
        likes: [String] = [],
        boosts: [String] = [],
        commentCount: Int = 0,
        shareCount: Int = 0,
        timestamp: Date = Date(),
        shareId: String? = nil,
        isHidden: Bool = false,
        siblingCircleNames: [String] = [],
        siblingPostIds: [String] = [],
        linkedCircleIds: [String] = [],
        linkedCircleNames: [String] = []
    ) {
        self.id = id
        self.circleId = circleId
        self.circleName = circleName
        self.linkedCircleIds = linkedCircleIds
        self.linkedCircleNames = linkedCircleNames
        self.authorId = authorId
        self.authorName = authorName
        self.authorUsername = authorUsername
        self.authorProfilePic = authorProfilePic
        self.helpKind = helpKind
        self.title = title
        self.body = body
        let urls = imageURLs.filter { !$0.isEmpty }
        self.imageURLs = urls
        self.imageURL = imageURL ?? urls.first
        self.likes = likes
        self.boosts = boosts
        self.commentCount = commentCount
        self.shareCount = shareCount
        self.timestamp = timestamp
        self.shareId = shareId
        self.isHidden = isHidden
        self.siblingCircleNames = siblingCircleNames
        self.siblingPostIds = siblingPostIds
    }

    /// Each boost lifts the post as if it were ~6 hours newer (Ask ranking).
    static let boostRankWeightSeconds: TimeInterval = 6 * 60 * 60

    var feedRankScore: TimeInterval {
        timestamp.timeIntervalSince1970 + Double(boosts.count) * Self.boostRankWeightSeconds
    }

    /// All image URLs for display (multi-image or legacy single).
    var allImageURLs: [String] {
        let multi = imageURLs.filter { !$0.isEmpty }
        if !multi.isEmpty { return multi }
        if let imageURL, !imageURL.isEmpty { return [imageURL] }
        return []
    }

    /// True for legacy multi-copy posts that were merged into one card in memory.
    /// Manage Groups is disabled for these (editing one copy would fork them).
    var isLegacyMergedCopy: Bool { !siblingPostIds.isEmpty }

    /// Linked groups as (id, name) pairs, falling back to the legacy shim fields
    /// for posts created before linked groups existed.
    var effectiveLinkedCircles: [LinkedCircle] {
        if !linkedCircleIds.isEmpty {
            return linkedCircleIds.enumerated().map { index, id in
                LinkedCircle(id: id, name: index < linkedCircleNames.count ? linkedCircleNames[index] : "")
            }
        }
        guard !circleId.isEmpty || !circleName.isEmpty else { return [] }
        return [LinkedCircle(id: circleId, name: circleName)]
    }

    /// All group badges to show on a feed card. Linked names win; legacy merged
    /// cards fall back to the shim + sibling names.
    var displayCircleNames: [String] {
        if !linkedCircleNames.isEmpty {
            var names: [String] = []
            for name in linkedCircleNames {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                if !names.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                    names.append(trimmed)
                }
            }
            return names
        }
        var names: [String] = []
        for name in [circleName] + siblingCircleNames {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if !names.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                names.append(trimmed)
            }
        }
        return names
    }

    /// Primary + sibling Firestore document ids.
    var allPostIds: [String] {
        ([id] + siblingPostIds).filter { !$0.isEmpty }
    }
}
