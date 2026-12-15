//
//  Circle.swift
//  Helpdecks
//

import Foundation
import SwiftData

enum CircleCategory: String, Codable, CaseIterable, Identifiable, Hashable {
    case housing = "Housing"
    case buySell = "Buy & Sell"
    case jobs = "Jobs & Gigs"
    case food = "Food & Deals"
    case services = "Services"
    case medical = "Medical"
    case legal = "Legal"
    case business = "Business"
    case events = "Events"
    case charity = "Charity"
    // Legacy (still decode old Firestore values)
    case tech = "Tech"
    case classified = "Classified"
    case education = "Education"
    case promotions = "Promotions"

    var id: String { rawValue }

    /// Active Circles · Topics categories (excludes legacy Firestore values).
    static var topicCases: [CircleCategory] {
        [.housing, .buySell, .jobs, .food, .services, .medical, .legal, .business, .events, .charity]
    }

    var circleId: String {
        switch self {
        case .housing: return "circle_housing"
        case .buySell, .classified: return "circle_classified"
        case .jobs: return "circle_jobs"
        case .food: return "circle_food"
        case .services: return "circle_services"
        case .medical: return "circle_medical"
        case .legal: return "circle_legal"
        case .business: return "circle_business"
        case .events: return "circle_events"
        case .charity: return "circle_charity"
        case .tech: return "circle_tech"
        case .education: return "circle_education"
        case .promotions: return "circle_giveaway_promotions"
        }
    }

    var icon: String {
        switch self {
        case .housing: return "house.fill"
        case .buySell, .classified: return "bag.fill"
        case .jobs: return "briefcase.fill"
        case .food: return "fork.knife"
        case .services: return "wrench.and.screwdriver.fill"
        case .medical: return "cross.case.fill"
        case .legal: return "scalemass.fill"
        case .business: return "storefront.fill"
        case .events: return "calendar"
        case .charity: return "heart.fill"
        case .tech: return "desktopcomputer"
        case .education: return "graduationcap.fill"
        case .promotions: return "megaphone.fill"
        }
    }

    var color: String {
        switch self {
        case .housing, .business, .tech: return "blue"
        case .buySell, .classified: return "orange"
        case .jobs: return "indigo"
        case .food: return "red"
        case .services: return "gray"
        case .medical, .charity: return "green"
        case .legal: return "gray"
        case .events, .promotions: return "pink"
        case .education: return "teal"
        }
    }
}

@Model
final class Circle {
    @Attribute(.unique) var id: String
    var name: String
    var circleDescription: String
    var iconName: String
    var category: String
    var creatorId: String?
    var adminIds: [String]
    var memberIds: [String]
    var followerCount: Int
    var isPromoted: Bool
    var inviteCode: String?
    var isPublic: Bool
    var isArchived: Bool
    var createdAt: Date
    var groupType: String  // "interest" | "location"
    var country: String?
    var region: String?
    var isPopular: Bool

    init(
        id: String = UUID().uuidString,
        name: String,
        circleDescription: String = "",
        iconName: String = "circle.grid.3x3.fill",
        category: String = "",
        creatorId: String? = nil,
        adminIds: [String] = [],
        memberIds: [String] = [],
        followerCount: Int = 0,
        isPromoted: Bool = false,
        inviteCode: String? = nil,
        isPublic: Bool = true,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        groupType: String = "interest",
        country: String? = nil,
        region: String? = nil,
        isPopular: Bool = false
    ) {
        self.id = id
        self.name = name
        self.circleDescription = circleDescription
        self.iconName = iconName
        self.category = category
        self.creatorId = creatorId
        self.adminIds = adminIds
        self.memberIds = memberIds
        self.followerCount = followerCount
        self.isPromoted = isPromoted
        self.inviteCode = inviteCode
        self.isPublic = isPublic
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.groupType = groupType
        self.country = country
        self.region = region
        self.isPopular = isPopular
    }

    /// Nationwide group (e.g. United States), not a state or city subdivision.
    var isCountryLevelGroup: Bool {
        groupType == "location" && country != nil && (region == nil || region?.isEmpty == true)
    }
}
