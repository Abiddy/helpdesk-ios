//
//  MessageRequestService.swift
//  Helpdecks
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
class MessageRequestService: ObservableObject {
    private let db = Firestore.firestore()
    private var messageRequestsCollection: CollectionReference {
        db.collection("messageRequests")
    }
    private var notificationsCollection: CollectionReference {
        db.collection("notifications")
    }

    /// Pending offers **to the current user** (they are the post author / recipient). Drives the Messages tab badge.
    @Published private(set) var pendingIncomingRequestCount: Int = 0

    private var pendingIncomingListener: ListenerRegistration?

    // MARK: - Pending offers badge (real-time)

    /// Call after sign-in when the main app shell is shown (e.g. onboarding completed). Stops automatically when you call `stopListeningForPendingIncomingOffers()` on sign-out.
    func startListeningForPendingIncomingOffers() {
        stopListeningForPendingIncomingOffers()
        guard let uid = Auth.auth().currentUser?.uid else {
            pendingIncomingRequestCount = 0
            return
        }

        // Single-field query so a composite index is not required.
        let query = messageRequestsCollection
            .whereField("recipientId", isEqualTo: uid)

        pendingIncomingListener = query.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let error {
                    #if DEBUG
                    print("[MessageRequestService] pending offers listener: \(error.localizedDescription)")
                    #endif
                    return
                }
                guard let snapshot else {
                    self.pendingIncomingRequestCount = 0
                    return
                }
                self.pendingIncomingRequestCount = snapshot.documents.filter {
                    ($0.data()["status"] as? String) == MessageRequest.MessageRequestStatus.pending.rawValue
                }.count
            }
        }
    }

    func stopListeningForPendingIncomingOffers() {
        pendingIncomingListener?.remove()
        pendingIncomingListener = nil
        pendingIncomingRequestCount = 0
    }

    // MARK: - Submit Offer to Help

    func submitOfferToHelp(post: Post) async throws {
        guard let currentUserId = Auth.auth().currentUser?.uid else {
            throw MessageRequestError.notAuthenticated
        }
        guard currentUserId != post.authorId else {
            throw MessageRequestError.cannotOfferOnOwnPost
        }

        let userDoc = try await db.collection("users").document(currentUserId).getDocument()
        let currentUserName = userDoc.data()?["name"] as? String ?? "Unknown"
        let currentUserPic = userDoc.data()?["profilePictureURL"] as? String

        let requestId = UUID().uuidString
        let data: [String: Any] = [
            "id": requestId,
            "requesterId": currentUserId,
            "requesterName": currentUserName,
            "requesterProfilePic": currentUserPic as Any,
            "recipientId": post.authorId,
            "recipientName": post.authorName,
            "postId": post.id,
            "postTitle": post.title,
            "postCircleName": post.circleName,
            "sourceType": "post",
            "status": "pending",
            "createdAt": Timestamp(date: Date()),
            "chatId": NSNull()
        ]

        try await messageRequestsCollection.document(requestId).setData(data)
        try await createNotification(
            userId: post.authorId,
            type: "offer_to_help",
            title: "Someone offered to help",
            body: "\(currentUserName) wants to help with \"\(post.title)\"",
            data: ["messageRequestId": requestId, "postId": post.id, "sourceType": "post"]
        )
    }

    // MARK: - Message button (direct chat, no accept step)

    struct DirectChatTarget: Identifiable, Hashable {
        let chatId: String
        let otherUserId: String
        let otherUserName: String
        let postId: String
        let postTitle: String
        var id: String { chatId }
    }

    /// Opens (or reuses) the 1:1 chat with a post's author and links the post to it.
    /// The chat shows up in Messages for both people straight away.
    func startDirectChat(post: Post) async throws -> DirectChatTarget {
        guard let currentUserId = Auth.auth().currentUser?.uid else {
            throw MessageRequestError.notAuthenticated
        }
        guard currentUserId != post.authorId else {
            throw MessageRequestError.cannotOfferOnOwnPost
        }
        let otherId = post.authorId
        let chatId = [currentUserId, otherId].sorted().joined(separator: "_")
        let title = post.title.isEmpty ? String(post.body.prefix(80)) : post.title
        let otherName = post.authorName

        // 1) Chat document with this post on its timeline.
        try await upsertChat(
            chatId: chatId,
            participants: [currentUserId, otherId],
            item: ["id": post.id, "title": title, "sourceType": "post"]
        )

        // 2) An approved "direct" request so both inboxes list the chat (once per pair).
        let existing = try await messageRequestsCollection
            .whereField("requesterId", isEqualTo: currentUserId)
            .whereField("recipientId", isEqualTo: otherId)
            .getDocuments()
        let alreadyListed = existing.documents.contains { ($0.data()["chatId"] as? String) == chatId }

        let userDoc = try await db.collection("users").document(currentUserId).getDocument()
        let myName = userDoc.data()?["name"] as? String ?? "Someone"
        let myPic = userDoc.data()?["profilePictureURL"] as? String

        if !alreadyListed {
            let requestId = UUID().uuidString
            try await messageRequestsCollection.document(requestId).setData([
                "id": requestId,
                "requesterId": currentUserId,
                "requesterName": myName,
                "requesterProfilePic": myPic as Any,
                "recipientId": otherId,
                "recipientName": otherName,
                "postId": post.id,
                "postTitle": title,
                "postCircleName": post.circleName,
                "sourceType": "post",
                "status": "approved",
                "kind": "direct",
                "chatId": chatId,
                "createdAt": Timestamp(date: Date()),
            ])
        }

        try? await createNotification(
            userId: otherId,
            type: "direct_message",
            title: "\(myName) wants to chat",
            body: "About \"\(title)\"",
            data: ["chatId": chatId, "postId": post.id]
        )

        return DirectChatTarget(chatId: chatId, otherUserId: otherId, otherUserName: otherName, postId: post.id, postTitle: title)
    }

    /// Creates the chat if needed and adds `item` to its timeline (newest first, no duplicates).
    private func upsertChat(chatId: String, participants: [String], item: [String: Any]) async throws {
        let chatRef = db.collection(Constants.FirestoreCollections.privateChats).document(chatId)
        let snap = try await chatRef.getDocument()
        let existing = snap.data() ?? [:]
        var linkedItems = existing["linkedItems"] as? [[String: Any]] ?? []
        let itemId = item["id"] as? String ?? ""
        if !itemId.isEmpty, !linkedItems.contains(where: { ($0["id"] as? String) == itemId }) {
            var entry = item
            entry["createdAt"] = Timestamp(date: Date())
            linkedItems.insert(entry, at: 0)
        }
        var data: [String: Any] = [
            "id": chatId,
            "participantIds": participants,
            "linkedItems": linkedItems,
        ]
        if existing["createdAt"] == nil { data["createdAt"] = Timestamp(date: Date()) }
        try await chatRef.setData(data, merge: true)
    }

    /// HelpDeck swipe-right: notify the card author and create a pending inbox offer.
    func submitOfferToHelp(card: HelpCard) async throws {
        guard let currentUserId = Auth.auth().currentUser?.uid else {
            throw MessageRequestError.notAuthenticated
        }
        guard currentUserId != card.authorId else {
            throw MessageRequestError.cannotOfferOnOwnPost
        }

        let userDoc = try await db.collection("users").document(currentUserId).getDocument()
        let currentUserName = userDoc.data()?["name"] as? String ?? "Unknown"
        let currentUserPic = userDoc.data()?["profilePictureURL"] as? String

        let requestId = UUID().uuidString
        let data: [String: Any] = [
            "id": requestId,
            "requesterId": currentUserId,
            "requesterName": currentUserName,
            "requesterProfilePic": currentUserPic as Any,
            "recipientId": card.authorId,
            "recipientName": card.authorName,
            "postId": card.id,
            "postTitle": card.title,
            "postCircleName": "",
            "sourceType": "helpCard",
            "status": "pending",
            "createdAt": Timestamp(date: Date()),
            "chatId": NSNull()
        ]

        try await messageRequestsCollection.document(requestId).setData(data)
        try await createNotification(
            userId: card.authorId,
            type: "offer_to_help",
            title: "Someone wants to help",
            body: "\(currentUserName) wants to help with your HelpDeck post \"\(card.title)\"",
            data: ["messageRequestId": requestId, "postId": card.id, "sourceType": "helpCard"]
        )
    }

    /// Profile “Mention” — sends a pending inbox request so the other person can accept and chat.
    func submitMention(
        toUserId recipientId: String,
        recipientName: String
    ) async throws {
        guard let currentUserId = Auth.auth().currentUser?.uid else {
            throw MessageRequestError.notAuthenticated
        }
        guard currentUserId != recipientId else {
            throw MessageRequestError.cannotOfferOnOwnPost
        }

        let userDoc = try await db.collection("users").document(currentUserId).getDocument()
        let currentUserName = userDoc.data()?["name"] as? String ?? "Unknown"
        let currentUserPic = userDoc.data()?["profilePictureURL"] as? String

        let requestId = UUID().uuidString
        let data: [String: Any] = [
            "id": requestId,
            "requesterId": currentUserId,
            "requesterName": currentUserName,
            "requesterProfilePic": currentUserPic as Any,
            "recipientId": recipientId,
            "recipientName": recipientName,
            "postId": "",
            "postTitle": "Mention",
            "postCircleName": "",
            "sourceType": "mention",
            "status": "pending",
            "createdAt": Timestamp(date: Date()),
            "chatId": NSNull()
        ]

        try await messageRequestsCollection.document(requestId).setData(data)
        try await createNotification(
            userId: recipientId,
            type: "offer_to_help",
            title: "Someone mentioned you",
            body: "\(currentUserName) wants to connect on HelpDesk",
            data: ["messageRequestId": requestId]
        )
    }

    // MARK: - Fetch Message Requests

    func fetchIncomingRequests(userId: String) async throws -> [MessageRequest] {
        try await fetchUserMessageRequests(userId: userId)
    }

    /// All help offers and chats where the user is the post author (recipient) or the helper (requester).
    func fetchUserMessageRequests(userId: String) async throws -> [MessageRequest] {
        async let incomingSnap = messageRequestsCollection
            .whereField("recipientId", isEqualTo: userId)
            .getDocuments()
        async let outgoingSnap = messageRequestsCollection
            .whereField("requesterId", isEqualTo: userId)
            .getDocuments()

        let (incoming, outgoing) = try await (incomingSnap, outgoingSnap)
        var byId: [String: MessageRequest] = [:]
        for doc in incoming.documents + outgoing.documents {
            if let item = messageRequestFromDocument(doc) {
                byId[item.id] = item
            }
        }
        return Array(byId.values).sorted { $0.createdAt > $1.createdAt }
    }

    func fetchPendingCount(userId: String) async throws -> Int {
        let snapshot = try await messageRequestsCollection
            .whereField("recipientId", isEqualTo: userId)
            .whereField("status", isEqualTo: "pending")
            .getDocuments()
        return snapshot.count
    }

    // MARK: - Approve / Deny

    func approveRequest(_ request: MessageRequest) async throws {
        let chatId = [request.requesterId, request.recipientId].sorted().joined(separator: "_")
        let chatRef = db.collection(Constants.FirestoreCollections.privateChats).document(chatId)

        // Append this ask to a timeline so one chat can cover many posts/cards.
        let snap = try await chatRef.getDocument()
        let existing = snap.data() ?? [:]
        var linkedItems = existing["linkedItems"] as? [[String: Any]] ?? []
        // Migrate legacy single linked post into the timeline array.
        if linkedItems.isEmpty,
           let legacyId = existing["postId"] as? String,
           !legacyId.isEmpty {
            linkedItems = [[
                "id": legacyId,
                "title": (existing["postTitle"] as? String) ?? "",
                "sourceType": (existing["sourceType"] as? String) ?? "post",
                "createdAt": existing["createdAt"] as? Timestamp ?? Timestamp(date: Date()),
            ]]
        }
        let already = linkedItems.contains { ($0["id"] as? String) == request.postId }
        if !already, !request.postId.isEmpty {
            linkedItems.insert([
                "id": request.postId,
                "title": request.postTitle,
                "sourceType": request.sourceType,
                "createdAt": Timestamp(date: Date()),
            ], at: 0)
        }

        var chatData: [String: Any] = [
            "id": chatId,
            "participantIds": [request.requesterId, request.recipientId],
            "postId": request.postId,
            "postTitle": request.postTitle,
            "sourceType": request.sourceType,
            "linkedItems": linkedItems,
        ]
        if snap.data()?["createdAt"] == nil {
            chatData["createdAt"] = Timestamp(date: Date())
        }
        try await chatRef.setData(chatData, merge: true)

        try await messageRequestsCollection.document(request.id).updateData([
            "status": "approved",
            "chatId": chatId
        ])

        try await createNotification(
            userId: request.requesterId,
            type: "offer_approved",
            title: "Your offer was accepted",
            body: "\(request.recipientName) accepted your help offer. Open Help offers to chat.",
            data: ["chatId": chatId, "messageRequestId": request.id]
        )
    }

    func denyRequest(_ request: MessageRequest) async throws {
        try await messageRequestsCollection.document(request.id).updateData([
            "status": "denied"
        ])
    }

    /// Removes the request document (e.g. swipe-to-delete in inbox).
    func deleteRequest(_ request: MessageRequest) async throws {
        try await messageRequestsCollection.document(request.id).delete()
    }

    // MARK: - Direct chat messages

    func fetchChatMessages(chatId: String) async throws -> [StoredChatMessage] {
        let snapshot = try await db.collection(Constants.FirestoreCollections.privateChats)
            .document(chatId)
            .collection("messages")
            .order(by: "createdAt", descending: false)
            .getDocuments()

        return snapshot.documents.compactMap { storedChatMessage(from: $0) }
    }

    /// Live updates so a sent message (and a demo reply) appear without pulling to refresh.
    func listenToChatMessages(
        chatId: String,
        onChange: @escaping ([StoredChatMessage]) -> Void
    ) -> ListenerRegistration {
        db.collection(Constants.FirestoreCollections.privateChats)
            .document(chatId)
            .collection("messages")
            .order(by: "createdAt", descending: false)
            .addSnapshotListener { snapshot, _ in
                let docs = snapshot?.documents ?? []
                Task { @MainActor in
                    onChange(docs.compactMap { self.storedChatMessage(from: $0) })
                }
            }
    }

    func sendChatMessage(chatId: String, text: String) async throws {
        try await writeChatMessage(chatId: chatId, text: text, simulatedSenderId: nil)
    }

    /// Writes a reply that displays as the other person (still authored by the signed-in user for security rules).
    func sendDemoReply(chatId: String, otherUserId: String, text: String) async throws {
        try await writeChatMessage(chatId: chatId, text: text, simulatedSenderId: otherUserId)
    }

    private func writeChatMessage(chatId: String, text: String, simulatedSenderId: String?) async throws {
        guard let senderId = Auth.auth().currentUser?.uid else {
            throw MessageRequestError.notAuthenticated
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try ContentFilter.validate(trimmed)

        let messageId = UUID().uuidString
        var data: [String: Any] = [
            "id": messageId,
            "text": trimmed,
            "senderId": senderId,
            "createdAt": Timestamp(date: Date()),
        ]
        if let simulatedSenderId, !simulatedSenderId.isEmpty {
            data["simulatedSenderId"] = simulatedSenderId
        }
        try await db.collection(Constants.FirestoreCollections.privateChats)
            .document(chatId)
            .collection("messages")
            .document(messageId)
            .setData(data)
    }

    private func storedChatMessage(from doc: QueryDocumentSnapshot) -> StoredChatMessage? {
        let d = doc.data()
        guard let text = d["text"] as? String,
              let senderId = d["senderId"] as? String else { return nil }
        return StoredChatMessage(
            id: d["id"] as? String ?? doc.documentID,
            text: text,
            senderId: senderId,
            simulatedSenderId: d["simulatedSenderId"] as? String,
            createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date()
        )
    }

    // MARK: - Notifications

    private func createNotification(
        userId: String,
        type: String,
        title: String,
        body: String,
        data: [String: String]
    ) async throws {
        let notifId = UUID().uuidString
        var notifData: [String: Any] = [
            "id": notifId,
            "userId": userId,
            "type": type,
            "title": title,
            "body": body,
            "createdAt": Timestamp(date: Date()),
            "read": false
        ]
        for (k, v) in data { notifData["data_\(k)"] = v }
        try await notificationsCollection.document(notifId).setData(notifData)
    }

    // MARK: - Helpers

    private func messageRequestFromDocument(_ doc: QueryDocumentSnapshot) -> MessageRequest? {
        let d = doc.data()
        return MessageRequest(
            id: d["id"] as? String ?? doc.documentID,
            requesterId: d["requesterId"] as? String ?? "",
            requesterName: d["requesterName"] as? String ?? "Unknown",
            requesterProfilePic: d["requesterProfilePic"] as? String,
            recipientId: d["recipientId"] as? String ?? "",
            recipientName: d["recipientName"] as? String ?? "Member",
            postId: d["postId"] as? String ?? "",
            postTitle: d["postTitle"] as? String ?? "",
            postCircleName: d["postCircleName"] as? String ?? "",
            sourceType: d["sourceType"] as? String ?? "post",
            status: MessageRequest.MessageRequestStatus(rawValue: d["status"] as? String ?? "pending") ?? .pending,
            createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
            chatId: d["chatId"] as? String
        )
    }
}

struct StoredChatMessage: Identifiable, Equatable {
    let id: String
    let text: String
    let senderId: String
    /// When set, the bubble is shown as this user (used for demo auto-replies).
    let simulatedSenderId: String?
    let createdAt: Date

    func isFromCurrentUser(_ currentUserId: String) -> Bool {
        if let simulatedSenderId, !simulatedSenderId.isEmpty {
            return simulatedSenderId == currentUserId
        }
        return senderId == currentUserId
    }
}

enum MessageRequestError: LocalizedError {
    case notAuthenticated
    case cannotOfferOnOwnPost

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Sign in to offer help."
        case .cannotOfferOnOwnPost:
            return "You can’t offer help on your own post."
        }
    }
}
