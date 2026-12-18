//
//  Constants.swift
//  Helpdecks
//

import Foundation
import CoreGraphics
import UIKit
import SwiftUI

struct Constants {
    /// Public web address that post links point to (served by the admin portal's /p/<id> page).
    /// Change this one value when a custom domain (e.g. helpdesk.app) is connected.
    static let shareBaseURL = "https://helpdesk-admin--community-d0f50.us-central1.hosted.app"

    static func shareURL(postId: String) -> URL {
        URL(string: "\(shareBaseURL)/p/\(postId)")!
    }

    /// Fixed height for location-group cover photos (group header banner).
    struct UI {
        static let groupCoverPhotoHeight: CGFloat = 200
        /// Post / feed cards — more rounded than standard 16pt.
        static let postCardCornerRadius: CGFloat = 22
        /// Softer canvas behind white cards (lighter than `systemGroupedBackground`).
        static let feedListBackground = Theme.uiBackground
        /// Help card palette (feed redesign).
        static let helpCardBackground = Theme.surface
        static let helpCardTeal = Color(red: 0.16, green: 0.55, blue: 0.42) // lifted for dark mode
        static let helpCardCategoryBackground = Theme.surfaceRaised
        /// Feed top bar — cream background + logo-matching green title.
        static let feedNavBackground = Theme.background
        /// Matches the LandingLogo / AppIcon green (~#28B463).
        static let feedNavTitleGreen = Color(red: 40 / 255, green: 180 / 255, blue: 99 / 255)
    }

    struct UserDefaultsKeys {
        /// Bump the version whenever the terms change so every user re-accepts.
        static let termsAccepted = "helpdesk_terms_accepted_v2"
        /// Legacy key from NDA gate; migrated automatically.
        static let ndaAcceptedLegacy = "ndaAccepted"
        static let hasSeenOnboarding = "hasSeenOnboarding"
    }

    struct FirestoreCollections {
        static let users = "users"
        static let circles = "circles"
        static let messages = "messages"
        static let privateChats = "privateChats"
        static let posts = "posts"
        static let helpCards = "helpCards"
        static let reports = "reports"
    }

    struct AppInfo {
        static let appName = "HelpDesk"
        static let supportEmail = "support@helpdecks.com"
    }

    /// Published Notion legal pages (Share → Publish). Must load in Safari without login.
    enum Legal {
        static let privacyPolicy = URL(string: "https://www.notion.so/helpdesklegal/Privacy-Policy-37a4a51de16880f39beaec63a13c776b")!
        static let termsOfService = URL(string: "https://www.notion.so/helpdesklegal/Terms-of-Service-37a4a51de168809d960dfffb5bf8412b")!
        static let communityGuidelines = URL(string: "https://www.notion.so/helpdesklegal/Community-Guidelines-37a4a51de16880468a71f72ac6cbfa70")!
        static let contact = URL(string: "mailto:\(AppInfo.supportEmail)")!
    }
}
