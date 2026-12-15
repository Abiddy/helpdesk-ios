//
//  PredefinedGroups.swift
//  Helpdecks
//
//  Legacy seed definitions for Interest / Location groups.
//  Production Explore / Circles load from Firestore; use the admin portal
//  "Seed defaults" action (or SeedDataService in DEBUG) to write these docs.
//

import Foundation

enum GroupType: String {
    case interest = "interest"
    case location = "location"
}

struct GroupDefinition {
    let id: String
    let name: String
    let groupType: GroupType
    let iconName: String
    let category: String
    let circleDescription: String
    let country: String?
    let region: String?
    let isPopular: Bool  // For US states: show in short list
}

enum PredefinedGroups {
    // MARK: - Interest / Topics (Circles · Topics)
    static let interestGroups: [GroupDefinition] = [
        GroupDefinition(id: "circle_housing", name: "Housing", groupType: .interest, iconName: "house.fill", category: "Housing",
                       circleDescription: "Rooms, rentals, roommates, and housing tips.", country: nil, region: nil, isPopular: true),
        // Legacy id `circle_classified` kept so existing joins/posts keep working; display name is Buy & Sell.
        GroupDefinition(id: "circle_classified", name: "Buy & Sell", groupType: .interest, iconName: "bag.fill", category: "Buy & Sell",
                       circleDescription: "Buy, sell, trade, and local listings in your community.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_jobs", name: "Jobs & Gigs", groupType: .interest, iconName: "briefcase.fill", category: "Jobs & Gigs",
                       circleDescription: "Job leads, gigs, referrals, and career help.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_food", name: "Food & Deals", groupType: .interest, iconName: "fork.knife", category: "Food & Deals",
                       circleDescription: "Food spots, grocery tips, and local deals.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_services", name: "Services", groupType: .interest, iconName: "wrench.and.screwdriver.fill", category: "Services",
                       circleDescription: "Local services — repairs, tutoring, moves, and more.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_medical", name: "Medical", groupType: .interest, iconName: "cross.case.fill", category: "Medical",
                       circleDescription: "Health questions, doctor recommendations, and wellness tips.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_legal", name: "Legal", groupType: .interest, iconName: "scalemass.fill", category: "Legal",
                       circleDescription: "Legal advice, attorney referrals, and know your rights.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_business", name: "Business", groupType: .interest, iconName: "storefront.fill", category: "Business",
                       circleDescription: "Entrepreneurship, freelancing, careers, and professional networking.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_events", name: "Events", groupType: .interest, iconName: "calendar", category: "Events",
                       circleDescription: "Community events, meetups, and gatherings.", country: nil, region: nil, isPopular: true),
        GroupDefinition(id: "circle_charity", name: "Charity", groupType: .interest, iconName: "heart.fill", category: "Charity",
                       circleDescription: "Donate, volunteer, and support local causes.", country: nil, region: nil, isPopular: true),
    ]

    /// Topics that should show "New" instead of a member count when count is still zero / seeding.
    static let newTopicIds: Set<String> = [
        "circle_housing", "circle_classified", "circle_jobs", "circle_food",
        "circle_services", "circle_events", "circle_charity",
    ]

    /// Ensures all predefined interest groups appear even when Firestore is missing newer entries.
    static func resolvedInterestGroups(remote: [Circle]) -> [Circle] {
        let remoteById = Dictionary(uniqueKeysWithValues: remote.map { ($0.id, $0) })
        return interestGroups.map { def in
            if let remote = remoteById[def.id] {
                remote.name = def.name
                remote.category = def.category
                remote.iconName = def.iconName
                remote.circleDescription = def.circleDescription
                return remote
            }
            return Circle(from: def, followerCount: 0)
        }
    }

    static func defaultFollowerCount(for name: String) -> Int {
        0
    }

    // MARK: - Country-level groups (nationwide, separate from states/cities)
    static let countryGroups: [GroupDefinition] = [
        GroupDefinition(
            id: "circle_country_us",
            name: "United States",
            groupType: .location,
            iconName: "globe.americas.fill",
            category: "Country",
            circleDescription: "Nationwide community across the United States.",
            country: "US",
            region: nil,
            isPopular: true
        ),
        GroupDefinition(
            id: "circle_country_in",
            name: "India",
            groupType: .location,
            iconName: "globe.asia.australia.fill",
            category: "Country",
            circleDescription: "Connect with helpers and neighbors across India.",
            country: "India",
            region: nil,
            isPopular: true
        ),
        GroupDefinition(
            id: "circle_country_pk",
            name: "Pakistan",
            groupType: .location,
            iconName: "globe.asia.australia.fill",
            category: "Country",
            circleDescription: "Community support across Pakistan.",
            country: "Pakistan",
            region: nil,
            isPopular: true
        ),
        GroupDefinition(
            id: "circle_country_sa",
            name: "Saudi Arabia",
            groupType: .location,
            iconName: "globe.europe.africa.fill",
            category: "Country",
            circleDescription: "Nationwide mutual aid across Saudi Arabia.",
            country: "Saudi Arabia",
            region: nil,
            isPopular: true
        ),
        GroupDefinition(
            id: "circle_country_ae",
            name: "United Arab Emirates",
            groupType: .location,
            iconName: "globe.europe.africa.fill",
            category: "Country",
            circleDescription: "Community across the UAE.",
            country: "UAE",
            region: nil,
            isPopular: true
        ),
        GroupDefinition(
            id: "circle_country_ca",
            name: "Canada",
            groupType: .location,
            iconName: "globe.americas.fill",
            category: "Country",
            circleDescription: "Nationwide community across Canada.",
            country: "Canada",
            region: nil,
            isPopular: true
        ),
    ]

    // MARK: - US States (all 50, popular 10 for short list)
    static let usPopularStates = ["California", "Texas", "Florida", "New York", "Pennsylvania", "Illinois", "Ohio", "Georgia", "North Carolina", "Michigan"]

    static let usAllStates = [
        "Alabama", "Alaska", "Arizona", "Arkansas", "California", "Colorado", "Connecticut",
        "Delaware", "Florida", "Georgia", "Hawaii", "Idaho", "Illinois", "Indiana", "Iowa",
        "Kansas", "Kentucky", "Louisiana", "Maine", "Maryland", "Massachusetts", "Michigan",
        "Minnesota", "Mississippi", "Missouri", "Montana", "Nebraska", "Nevada", "New Hampshire",
        "New Jersey", "New Mexico", "New York", "North Carolina", "North Dakota", "Ohio",
        "Oklahoma", "Oregon", "Pennsylvania", "Rhode Island", "South Carolina", "South Dakota",
        "Tennessee", "Texas", "Utah", "Vermont", "Virginia", "Washington", "West Virginia",
        "Wisconsin", "Wyoming"
    ]

    // MARK: - India (top 10 cities)
    static let indiaCities = [
        "Mumbai", "Delhi", "Bangalore", "Hyderabad", "Chennai", "Kolkata", "Pune", "Ahmedabad", "Jaipur", "Surat"
    ]

    // MARK: - Pakistan (top 10 cities)
    static let pakistanCities = [
        "Karachi", "Lahore", "Islamabad", "Faisalabad", "Rawalpindi", "Multan", "Peshawar", "Quetta", "Sargodha", "Sialkot"
    ]

    // MARK: - Saudi Arabia (top 10 cities)
    static let saudiCities = [
        "Riyadh", "Makkah", "Madinah", "Jeddah", "Dammam", "Khobar", "Taif", "Tabuk", "Abha", "Najran"
    ]

    // MARK: - UAE (top 10 cities)
    static let uaeCities = [
        "Dubai", "Abu Dhabi", "Sharjah", "Ajman", "Ras Al Khaimah", "Fujairah", "Umm Al Quwain", "Al Ain", "Khalifa City", "Mussafah"
    ]

    // MARK: - Build Location Groups
    static func allLocationGroups() -> [GroupDefinition] {
        var groups: [GroupDefinition] = countryGroups
        for state in usAllStates {
            let isPopular = usPopularStates.contains(state)
            groups.append(GroupDefinition(
                id: "circle_us_\(state.lowercased().replacingOccurrences(of: " ", with: "_"))",
                name: state,
                groupType: .location,
                iconName: "building.2.fill",
                category: "US",
                circleDescription: "Community in \(state).",
                country: "US",
                region: state,
                isPopular: isPopular
            ))
        }
        for city in indiaCities {
            groups.append(GroupDefinition(
                id: "circle_in_\(city.lowercased().replacingOccurrences(of: " ", with: "_"))",
                name: city,
                groupType: .location,
                iconName: "building.2.fill",
                category: "India",
                circleDescription: "Community in \(city), India.",
                country: "India",
                region: city,
                isPopular: true
            ))
        }
        for city in pakistanCities {
            groups.append(GroupDefinition(
                id: "circle_pk_\(city.lowercased().replacingOccurrences(of: " ", with: "_"))",
                name: city,
                groupType: .location,
                iconName: "building.2.fill",
                category: "Pakistan",
                circleDescription: "Community in \(city), Pakistan.",
                country: "Pakistan",
                region: city,
                isPopular: true
            ))
        }
        for city in saudiCities {
            groups.append(GroupDefinition(
                id: "circle_sa_\(city.lowercased().replacingOccurrences(of: " ", with: "_"))",
                name: city,
                groupType: .location,
                iconName: "building.2.fill",
                category: "Saudi Arabia",
                circleDescription: "Community in \(city), Saudi Arabia.",
                country: "Saudi Arabia",
                region: city,
                isPopular: true
            ))
        }
        for city in uaeCities {
            groups.append(GroupDefinition(
                id: "circle_ae_\(city.lowercased().replacingOccurrences(of: " ", with: "_"))",
                name: city,
                groupType: .location,
                iconName: "building.2.fill",
                category: "UAE",
                circleDescription: "Community in \(city), UAE.",
                country: "UAE",
                region: city,
                isPopular: true
            ))
        }
        return groups
    }

    static func resolvedLocationGroups(remote: [Circle], popularOnly: Bool = true) -> [Circle] {
        let definitions = popularOnly ? popularLocationGroups() : allLocationGroups()
        let remoteById = Dictionary(uniqueKeysWithValues: remote.map { ($0.id, $0) })
        return definitions.map { def in
            if let remote = remoteById[def.id] {
                remote.name = def.name
                remote.category = def.category
                remote.iconName = def.iconName
                remote.circleDescription = def.circleDescription
                remote.groupType = def.groupType.rawValue
                remote.country = def.country
                remote.region = def.region
                remote.isPopular = def.isPopular
                return remote
            }
            return Circle(from: def)
        }
    }

    static func popularLocationGroups() -> [GroupDefinition] {
        allLocationGroups().filter { $0.isPopular || $0.region == nil }
    }

    /// Nationwide country groups (not state/city subdivisions).
    static func countryLevelGroups() -> [GroupDefinition] {
        countryGroups
    }

    /// States and cities only.
    static func regionalLocationGroups() -> [GroupDefinition] {
        allLocationGroups().filter { $0.region != nil }
    }
}

// MARK: - Convert to Circle
extension Circle {
    convenience init(from definition: GroupDefinition, followerCount: Int = 0) {
        self.init(
            id: definition.id,
            name: definition.name,
            circleDescription: definition.circleDescription,
            iconName: definition.iconName,
            category: definition.category,
            creatorId: nil,
            adminIds: [],
            memberIds: [],
            followerCount: followerCount,
            isPromoted: false,
            inviteCode: nil,
            isPublic: true,
            createdAt: Date(),
            groupType: definition.groupType.rawValue,
            country: definition.country,
            region: definition.region,
            isPopular: definition.isPopular
        )
    }
}
