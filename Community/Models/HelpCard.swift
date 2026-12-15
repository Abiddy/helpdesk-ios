//
//  HelpCard.swift
//  HelpDeskCommunity
//

import Foundation
import SwiftData

enum HelpCardSkill: String, Codable, CaseIterable, Identifiable {
    case rides = "Rides"
    case tutoring = "Tutoring"
    case groceries = "Groceries"
    case techHelp = "Tech Help"
    case jobReferrals = "Job Referrals"
    case legal = "Legal"
    case medical = "Medical"
    case moving = "Moving"
    case repairs = "Repairs"
    case childcare = "Childcare"
    case translation = "Translation"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .rides: return "car.fill"
        case .tutoring: return "book.fill"
        case .groceries: return "cart.fill"
        case .techHelp: return "desktopcomputer"
        case .jobReferrals: return "briefcase.fill"
        case .legal: return "scalemass.fill"
        case .medical: return "cross.case.fill"
        case .moving: return "box.truck.fill"
        case .repairs: return "wrench.and.screwdriver.fill"
        case .childcare: return "figure.and.child.holdinghands"
        case .translation: return "character.bubble.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }
}

enum HelpCardStatus: String, Codable {
    case open
    case matched
    case closed
}

enum HelpCardUrgency: String, Codable, CaseIterable {
    case normal = "Normal"
    case urgent = "Urgent Today"
}

@Model
final class HelpCard {
    @Attribute(.unique) var id: String
    var authorId: String
    var authorName: String
    var authorUsername: String?
    var authorProfilePic: String?
    var title: String
    var cardDescription: String
    var skill: String
    /// Keyword tags describing the kind of help (shown as chips on the deck card).
    var keywords: [String]
    /// `HelpPostKind` raw value (`get` = Ask, `give` = Offer). Defaults to Ask.
    var helpKind: String
    var urgency: String
    var isRemote: Bool
    var latitude: Double?
    var longitude: Double?
    var locationName: String?
    var imageURL: String?
    var circleId: String?
    var status: String
    var swipedRightUserIds: [String]
    var swipedLeftUserIds: [String]
    var timestamp: Date
    var expiresAt: Date?
    /// Admin-hidden cards stay in Firestore but are omitted from member decks.
    var isHidden: Bool

    var resolvedHelpKind: HelpPostKind {
        HelpPostKind(rawValue: helpKind) ?? .get
    }

    init(
        id: String = UUID().uuidString,
        authorId: String,
        authorName: String,
        authorUsername: String? = nil,
        authorProfilePic: String? = nil,
        title: String,
        cardDescription: String,
        skill: String = HelpCardSkill.other.rawValue,
        keywords: [String] = [],
        helpKind: String = HelpPostKind.get.rawValue,
        urgency: String = HelpCardUrgency.normal.rawValue,
        isRemote: Bool = false,
        latitude: Double? = nil,
        longitude: Double? = nil,
        locationName: String? = nil,
        imageURL: String? = nil,
        circleId: String? = nil,
        status: String = HelpCardStatus.open.rawValue,
        swipedRightUserIds: [String] = [],
        swipedLeftUserIds: [String] = [],
        timestamp: Date = Date(),
        expiresAt: Date? = nil,
        isHidden: Bool = false
    ) {
        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.authorUsername = authorUsername
        self.authorProfilePic = authorProfilePic
        self.title = title
        self.cardDescription = cardDescription
        self.skill = skill
        self.keywords = keywords
        self.helpKind = helpKind
        self.urgency = urgency
        self.isRemote = isRemote
        self.latitude = latitude
        self.longitude = longitude
        self.locationName = locationName
        self.imageURL = imageURL
        self.circleId = circleId
        self.status = status
        self.swipedRightUserIds = swipedRightUserIds
        self.swipedLeftUserIds = swipedLeftUserIds
        self.timestamp = timestamp
        self.expiresAt = expiresAt
        self.isHidden = isHidden
    }

    /// Chips for the deck card: keywords, then skill, then urgency cue.
    var displayKeywords: [String] {
        var tags: [String] = []
        for k in keywords {
            let t = k.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { continue }
            if !tags.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
                tags.append(t)
            }
        }
        if skill != HelpCardSkill.other.rawValue,
           !tags.contains(where: { $0.caseInsensitiveCompare(skill) == .orderedSame }) {
            tags.append(skill)
        }
        return tags
    }
}

/// Suggested help tags for create / deck display.
enum HelpKeywordCatalog {
    static let suggested: [String] = HelpCardSkill.allCases
        .filter { $0 != .other }
        .map(\.rawValue) + [
            "Advice",
            "Remote OK",
            "In person",
            "Tonight",
            "This week",
        ]
    static let maxKeywords = 6
}
