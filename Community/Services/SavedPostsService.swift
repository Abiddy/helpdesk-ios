//
//  SavedPostsService.swift
//  Helpdecks
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
class SavedPostsService: ObservableObject {
    @Published private(set) var savedPostIds: Set<String> = []

    private let db = Firestore.firestore()

    func loadSavedPosts() async {
        guard let uid = Auth.auth().currentUser?.uid else {
            savedPostIds = []
            return
        }

        do {
            let doc = try await db.collection("users").document(uid).getDocument()
            let ids = doc.data()?["savedPostIds"] as? [String] ?? []
            savedPostIds = Set(ids)
        } catch {
            #if DEBUG
            print("[SavedPostsService] loadSavedPosts error: \(error)")
            #endif
        }
    }

    func isSaved(_ postId: String) -> Bool {
        savedPostIds.contains(postId)
    }

    func toggleSave(postId: String) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = db.collection("users").document(uid)

        if savedPostIds.contains(postId) {
            savedPostIds.remove(postId)
            try? await ref.updateData(["savedPostIds": FieldValue.arrayRemove([postId])])
        } else {
            savedPostIds.insert(postId)
            try? await ref.updateData(["savedPostIds": FieldValue.arrayUnion([postId])])
        }
    }

    func clearLocalState() {
        savedPostIds = []
    }
}
