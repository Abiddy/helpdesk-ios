//
//  FollowService.swift
//  HelpDeskCommunity
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
class FollowService: ObservableObject {
    @Published var followingUserIds: Set<String> = []

    private let db = Firestore.firestore()

    func loadFollowing() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        do {
            let doc = try await db.collection("users").document(uid).getDocument()
            let ids = doc.data()?["followingUserIds"] as? [String] ?? []
            followingUserIds = Set(ids)
        } catch {
            #if DEBUG
            print("[FollowService] loadFollowing error: \(error)")
            #endif
        }
    }

    func isFollowing(_ userId: String) -> Bool {
        followingUserIds.contains(userId)
    }

    func toggleFollow(_ userId: String) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = db.collection("users").document(uid)

        if followingUserIds.contains(userId) {
            followingUserIds.remove(userId)
            try? await ref.updateData(["followingUserIds": FieldValue.arrayRemove([userId])])
        } else {
            followingUserIds.insert(userId)
            try? await ref.updateData(["followingUserIds": FieldValue.arrayUnion([userId])])
        }
    }

    // MARK: - People lists

    /// Users who follow `userId` (their `followingUserIds` contains it).
    func fetchFollowers(of userId: String) async -> [User] {
        do {
            let snapshot = try await db.collection("users")
                .whereField("followingUserIds", arrayContains: userId)
                .getDocuments()
            return snapshot.documents.compactMap { user(from: $0.data(), id: $0.documentID) }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } catch {
            return []
        }
    }

    /// Users that `userId` follows.
    func fetchFollowing(of userId: String) async -> [User] {
        do {
            let doc = try await db.collection("users").document(userId).getDocument()
            let ids = doc.data()?["followingUserIds"] as? [String] ?? []
            return await fetchUsers(ids: ids)
        } catch {
            return []
        }
    }

    func fetchUsers(ids: [String]) async -> [User] {
        var users: [User] = []
        for id in ids where !id.isEmpty {
            if let doc = try? await db.collection("users").document(id).getDocument(),
               let data = doc.data(),
               let user = user(from: data, id: doc.documentID) {
                users.append(user)
            }
        }
        return users.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func followerCount(of userId: String) async -> Int {
        await fetchFollowers(of: userId).count
    }

    private func user(from data: [String: Any], id: String) -> User? {
        User(
            id: data["id"] as? String ?? id,
            email: data["email"] as? String ?? "",
            name: data["name"] as? String ?? "User",
            username: data["username"] as? String,
            profilePictureURL: data["profilePictureURL"] as? String,
            location: data["location"] as? String,
            bio: data["bio"] as? String,
            skills: data["skills"] as? [String] ?? [],
            isEmailVerified: data["isEmailVerified"] as? Bool ?? false,
            blockedUsers: data["blockedUsers"] as? [String] ?? [],
            followingUserIds: data["followingUserIds"] as? [String] ?? [],
            joinedCircleIds: data["joinedCircleIds"] as? [String] ?? [],
            hasCompletedOnboarding: data["hasCompletedOnboarding"] as? Bool ?? true
        )
    }
}
