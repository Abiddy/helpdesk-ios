//
//  User.swift
//  Helpdecks
//

import Foundation
import SwiftData

@Model
final class User {
    @Attribute(.unique) var id: String
    var email: String
    var name: String
    /// Lowercase handle from email/password sign-up (OAuth users may omit).
    var username: String?
    var profilePictureURL: String?
    var location: String?
    var bio: String?
    /// Skills / professions the user can help with (shown as profile badges).
    var skills: [String]
    var latitude: Double?
    var longitude: Double?
    var isEmailVerified: Bool
    var createdAt: Date
    var lastSeen: Date
    var blockedUsers: [String]
    var followingUserIds: [String]
    var joinedCircleIds: [String]
    var hasCompletedOnboarding: Bool
    var notificationSettings: NotificationSettings?
    var chatSettings: ChatSettings?

    init(
        id: String = UUID().uuidString,
        email: String,
        name: String,
        username: String? = nil,
        profilePictureURL: String? = nil,
        location: String? = nil,
        bio: String? = nil,
        skills: [String] = [],
        latitude: Double? = nil,
        longitude: Double? = nil,
        isEmailVerified: Bool = false,
        createdAt: Date = Date(),
        lastSeen: Date = Date(),
        blockedUsers: [String] = [],
        followingUserIds: [String] = [],
        joinedCircleIds: [String] = [],
        hasCompletedOnboarding: Bool = false,
        notificationSettings: NotificationSettings? = nil,
        chatSettings: ChatSettings? = nil
    ) {
        self.id = id
        self.email = email
        self.name = name
        self.username = username
        self.profilePictureURL = profilePictureURL
        self.location = location
        self.bio = bio
        self.skills = skills
        self.latitude = latitude
        self.longitude = longitude
        self.isEmailVerified = isEmailVerified
        self.createdAt = createdAt
        self.lastSeen = lastSeen
        self.blockedUsers = blockedUsers
        self.followingUserIds = followingUserIds
        self.joinedCircleIds = joinedCircleIds
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.notificationSettings = notificationSettings
        self.chatSettings = chatSettings
    }
}

// MARK: - Supporting Models
struct NotificationSettings: Codable {
    var pushEnabled: Bool = true
    var soundEnabled: Bool = true
    var circleNotificationsEnabled: Bool = true
    var privateMessageNotificationsEnabled: Bool = true
}

struct ChatSettings: Codable {
    var readReceiptsEnabled: Bool = true
    var typingIndicatorsEnabled: Bool = true
    var lastSeenEnabled: Bool = true
}
