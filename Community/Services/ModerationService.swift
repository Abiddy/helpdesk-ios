//
//  ModerationService.swift
//  Helpdecks
//
//  Reporting and blocking (App Review Guideline 1.2). Reports land in the Firestore `reports`
//  collection and must be reviewed and acted on within 24 hours.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum ReportedContentType: String {
    case post
    case comment
    case helpCard
    case message
    case user
}

enum ReportReason: String, CaseIterable, Identifiable {
    case spam
    case harassment
    case hateSpeech
    case sexualContent
    case violence
    case scam
    case other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .spam: return "Spam"
        case .harassment: return "Harassment or bullying"
        case .hateSpeech: return "Hate speech or symbols"
        case .sexualContent: return "Nudity or sexual content"
        case .violence: return "Violence or threats"
        case .scam: return "Scam or fraud"
        case .other: return "Something else"
        }
    }
}

/// What a report or block action points at.
struct ModerationTarget {
    let contentType: ReportedContentType
    let contentId: String
    let authorId: String
    let authorName: String
    var contentText: String = ""
    var parentId: String? = nil
}

struct BlockedUserSummary: Identifiable {
    let id: String
    let name: String
    let username: String?
}

@MainActor
class ModerationService: ObservableObject {
    @Published private(set) var blockedUserIds: Set<String> = []
    @Published private(set) var hiddenContentKeys: Set<String> = []

    private let db = Firestore.firestore()
    private static let hiddenContentKeyPrefix = "helpdesk_hidden_content_"

    // MARK: - Load

    func load() async {
        guard let uid = Auth.auth().currentUser?.uid else {
            clearLocalState()
            return
        }
        hiddenContentKeys = Set(UserDefaults.standard.stringArray(forKey: Self.hiddenContentKeyPrefix + uid) ?? [])
        do {
            let doc = try await db.collection(Constants.FirestoreCollections.users).document(uid).getDocument()
            blockedUserIds = Set(doc.data()?["blockedUsers"] as? [String] ?? [])
        } catch {
            #if DEBUG
            print("[ModerationService] load error: \(error)")
            #endif
        }
    }

    func clearLocalState() {
        blockedUserIds = []
        hiddenContentKeys = []
    }

    // MARK: - Visibility

    func isBlocked(_ userId: String) -> Bool {
        !userId.isEmpty && blockedUserIds.contains(userId)
    }

    func shouldHide(_ type: ReportedContentType, id: String, authorId: String) -> Bool {
        isBlocked(authorId) || hiddenContentKeys.contains(Self.key(type, id))
    }

    // MARK: - Report

    /// Files a report for review and hides the content from the reporter immediately.
    func report(_ target: ModerationTarget, reason: ReportReason) async throws {
        hide(target)
        try await writeReport(target, reason: reason.rawValue)
    }

    // MARK: - Block

    /// Blocks the author: their content disappears instantly and the developer is notified via a report.
    func block(_ target: ModerationTarget) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        guard !target.authorId.isEmpty, target.authorId != uid else { return }

        blockedUserIds.insert(target.authorId)
        try await db.collection(Constants.FirestoreCollections.users).document(uid)
            .updateData(["blockedUsers": FieldValue.arrayUnion([target.authorId])])
        try await writeReport(target, reason: "blocked_user")
    }

    func unblock(_ userId: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        blockedUserIds.remove(userId)
        try await db.collection(Constants.FirestoreCollections.users).document(uid)
            .updateData(["blockedUsers": FieldValue.arrayRemove([userId])])
    }

    func fetchBlockedUsers() async -> [BlockedUserSummary] {
        var result: [BlockedUserSummary] = []
        for id in blockedUserIds.sorted() {
            let data = try? await db.collection(Constants.FirestoreCollections.users).document(id).getDocument().data()
            result.append(BlockedUserSummary(
                id: id,
                name: data?["name"] as? String ?? "HelpDesk member",
                username: data?["username"] as? String
            ))
        }
        return result
    }

    // MARK: - Helpers

    private func hide(_ target: ModerationTarget) {
        hiddenContentKeys.insert(Self.key(target.contentType, target.contentId))
        guard let uid = Auth.auth().currentUser?.uid else { return }
        UserDefaults.standard.set(Array(hiddenContentKeys), forKey: Self.hiddenContentKeyPrefix + uid)
    }

    private func writeReport(_ target: ModerationTarget, reason: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        let ref = db.collection(Constants.FirestoreCollections.reports).document()
        var data: [String: Any] = [
            "id": ref.documentID,
            "reporterId": uid,
            "reportedUserId": target.authorId,
            "reportedUserName": target.authorName,
            "contentType": target.contentType.rawValue,
            "contentId": target.contentId,
            "contentText": String(target.contentText.prefix(1000)),
            "reason": reason,
            "status": "open",
            "createdAt": FieldValue.serverTimestamp(),
        ]
        if let parentId = target.parentId {
            data["parentId"] = parentId
        }
        try await ref.setData(data)
    }

    private static func key(_ type: ReportedContentType, _ id: String) -> String {
        "\(type.rawValue):\(id)"
    }
}
