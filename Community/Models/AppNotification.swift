//
//  AppNotification.swift
//  Helpdecks
//

import Foundation

struct AppNotification: Identifiable, Hashable {
    let id: String
    let userId: String
    let type: String
    let title: String
    let body: String
    let createdAt: Date
    var isRead: Bool
    var data: [String: String]

    var systemIcon: String {
        switch type {
        case "offer_to_help", "mention":
            return "hand.wave"
        case "offer_approved":
            return "checkmark.bubble"
        case "comment", "new_comment":
            return "bubble.left"
        case "like", "post_liked":
            return "heart.fill"
        case "follow", "new_follower":
            return "person.badge.plus"
        case "help_card", "help_match":
            return "heart.text.square"
        default:
            return "bell.fill"
        }
    }
}
