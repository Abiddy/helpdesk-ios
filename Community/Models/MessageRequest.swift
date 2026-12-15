//
//  MessageRequest.swift
//  Helpdecks
//

import Foundation

/// Represents a request to help someone (from a post or HelpDeck card). Recipient can approve or deny.
struct MessageRequest: Identifiable {
    let id: String
    let requesterId: String
    let requesterName: String
    let requesterProfilePic: String?
    let recipientId: String
    let recipientName: String
    /// Linked feed post id **or** HelpDeck card id (see `sourceType`).
    let postId: String
    let postTitle: String
    let postCircleName: String
    /// `"post"` (default) or `"helpCard"`.
    let sourceType: String
    let status: MessageRequestStatus
    let createdAt: Date
    var chatId: String? // Set when approved; used for direct messaging

    enum MessageRequestStatus: String, Codable {
        case pending
        case approved
        case denied
    }

    var isHelpCardSource: Bool { sourceType == "helpCard" }

    /// The other person in this help offer / chat for the signed-in user.
    func counterparty(for userId: String) -> (id: String, name: String, profilePic: String?) {
        if userId == requesterId {
            return (recipientId, recipientName, nil)
        }
        return (requesterId, requesterName, requesterProfilePic)
    }

    var isIncomingOffer: Bool {
        status == .pending
    }
}
