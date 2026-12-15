//
//  CircleService.swift
//  Helpdecks
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
class CircleService: ObservableObject {
    private let db = Firestore.firestore()
    private var circlesCollection: CollectionReference { db.collection("circles") }

    // MARK: - Create

    func createCircle(name: String, description: String, isPublic: Bool) async throws -> Circle {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }

        let inviteCode = isPublic ? nil : generateInviteCode()

        let circle = Circle(
            name: name,
            circleDescription: description,
            creatorId: userId,
            adminIds: [userId],
            memberIds: [userId],
            inviteCode: inviteCode,
            isPublic: isPublic
        )

        let data: [String: Any] = [
            "id": circle.id,
            "name": circle.name,
            "circleDescription": circle.circleDescription,
            "iconName": circle.iconName,
            "category": circle.category,
            "creatorId": circle.creatorId as Any,
            "adminIds": circle.adminIds,
            "memberIds": circle.memberIds,
            "followerCount": circle.followerCount,
            "isPromoted": circle.isPromoted,
            "inviteCode": circle.inviteCode as Any,
            "isPublic": circle.isPublic,
            "createdAt": Timestamp(date: circle.createdAt)
        ]

        try await circlesCollection.document(circle.id).setData(data)
        return circle
    }

    // MARK: - Fetch

    func fetchPromotedCircles() async throws -> [Circle] {
        let snapshot = try await circlesCollection
            .whereField("isPromoted", isEqualTo: true)
            .getDocuments()

        return snapshot.documents
            .compactMap { circleFromDocument($0) }
            .sorted { $0.followerCount > $1.followerCount }
    }

    func fetchMyCircles() async throws -> [Circle] {
        guard let userId = Auth.auth().currentUser?.uid else { return [] }

        let snapshot = try await circlesCollection
            .whereField("memberIds", arrayContains: userId)
            .getDocuments()

        return snapshot.documents
            .compactMap { circleFromDocument($0) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func fetchPublicCircles() async throws -> [Circle] {
        let snapshot = try await circlesCollection
            .whereField("isPublic", isEqualTo: true)
            .getDocuments()

        return snapshot.documents
            .compactMap { circleFromDocument($0) }
            .filter { !$0.isArchived }
            .sorted { $0.followerCount > $1.followerCount }
    }

    // MARK: - Join / Leave

    /// Idempotent join: only increments `followerCount` when the user is newly added.
    func joinCircle(circleId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        let ref = circlesCollection.document(circleId)
        let snapshot = try await ref.getDocument()
        guard snapshot.exists else { return }
        let members = snapshot.data()?["memberIds"] as? [String] ?? []
        if members.contains(userId) { return }
        try await ref.updateData([
            "memberIds": FieldValue.arrayUnion([userId]),
            "followerCount": FieldValue.increment(Int64(1))
        ])
    }

    /// Idempotent leave: only decrements when the user was actually a member.
    func leaveCircle(circleId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        let ref = circlesCollection.document(circleId)
        let snapshot = try await ref.getDocument()
        guard snapshot.exists else { return }
        let members = snapshot.data()?["memberIds"] as? [String] ?? []
        guard members.contains(userId) else { return }
        let current = snapshot.data()?["followerCount"] as? Int ?? members.count
        try await ref.updateData([
            "memberIds": FieldValue.arrayRemove([userId]),
            "followerCount": max(0, current - 1)
        ])
    }

    func fetchCircle(id: String) async throws -> Circle? {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let snap = try await circlesCollection.document(trimmed).getDocument()
        guard snap.exists else { return nil }
        return circleFromData(snap.data() ?? [:], documentID: snap.documentID)
    }

    func joinByInviteCode(_ code: String) async throws -> Circle? {
        let snapshot = try await circlesCollection
            .whereField("inviteCode", isEqualTo: code)
            .getDocuments()

        guard let doc = snapshot.documents.first,
              let circle = circleFromDocument(doc) else { return nil }

        try await joinCircle(circleId: circle.id)
        return circle
    }

    /// Count of urgent help cards in a circle.
    func urgentCardCount(circleId: String) async throws -> Int {
        let snapshot = try await db.collection("helpCards")
            .whereField("circleId", isEqualTo: circleId)
            .whereField("status", isEqualTo: HelpCardStatus.open.rawValue)
            .whereField("urgency", isEqualTo: HelpCardUrgency.urgent.rawValue)
            .getDocuments()
        return snapshot.count
    }

    // MARK: - Helpers

    private func generateInviteCode() -> String {
        let chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
        return String((0..<6).map { _ in chars.randomElement()! })
    }

    private func circleFromDocument(_ doc: QueryDocumentSnapshot) -> Circle? {
        circleFromData(doc.data(), documentID: doc.documentID)
    }

    private func circleFromData(_ d: [String: Any], documentID: String) -> Circle? {
        let name = (d["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !name.isEmpty || d["id"] != nil else { return nil }
        return Circle(
            id: d["id"] as? String ?? documentID,
            name: name.isEmpty ? "Group" : name,
            circleDescription: d["circleDescription"] as? String ?? d["deckDescription"] as? String ?? "",
            iconName: d["iconName"] as? String ?? "circle.grid.3x3.fill",
            category: d["category"] as? String ?? "",
            creatorId: d["creatorId"] as? String,
            adminIds: d["adminIds"] as? [String] ?? [],
            memberIds: d["memberIds"] as? [String] ?? [],
            followerCount: d["followerCount"] as? Int ?? (d["memberIds"] as? [String])?.count ?? 0,
            isPromoted: d["isPromoted"] as? Bool ?? false,
            inviteCode: d["inviteCode"] as? String,
            isPublic: d["isPublic"] as? Bool ?? true,
            isArchived: d["isArchived"] as? Bool ?? false,
            createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
            groupType: d["groupType"] as? String ?? "interest",
            country: d["country"] as? String,
            region: d["region"] as? String,
            isPopular: d["isPopular"] as? Bool ?? false
        )
    }

    // MARK: - Predefined Groups

    func fetchInterestGroups() async throws -> [Circle] {
        let snapshot = try await circlesCollection
            .whereField("groupType", isEqualTo: "interest")
            .getDocuments()
        return snapshot.documents
            .compactMap { circleFromDocument($0) }
            .filter { isVisibleCatalogCircle($0) }
            .sorted { $0.followerCount > $1.followerCount }
    }

    func fetchLocationGroups(popularOnly: Bool) async throws -> [Circle] {
        let snapshot: QuerySnapshot
        if popularOnly {
            snapshot = try await circlesCollection
                .whereField("groupType", isEqualTo: "location")
                .whereField("isPopular", isEqualTo: true)
                .getDocuments()
        } else {
            snapshot = try await circlesCollection
                .whereField("groupType", isEqualTo: "location")
                .getDocuments()
        }
        return snapshot.documents
            .compactMap { circleFromDocument($0) }
            .filter { isVisibleCatalogCircle($0) }
            .sorted { ($0.country ?? "", $0.name) < ($1.country ?? "", $1.name) }
    }

    /// Catalog circles shown in Explore / pickers (excludes archived / hidden).
    private func isVisibleCatalogCircle(_ circle: Circle) -> Bool {
        circle.isPublic && !circle.isArchived
    }

}
