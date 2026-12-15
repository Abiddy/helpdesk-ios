//
//  NotificationService.swift
//  Helpdecks
//
//  Loads in-app notifications written by help offers, mentions, likes, etc.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class NotificationService: ObservableObject {
    @Published private(set) var notifications: [AppNotification] = []
    @Published private(set) var unreadCount: Int = 0
    @Published private(set) var isLoading = false
    @Published private(set) var loadError: String?

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    private var collection: CollectionReference {
        db.collection("notifications")
    }

    func startListening() {
        stopListening()
        guard let uid = Auth.auth().currentUser?.uid else {
            notifications = []
            unreadCount = 0
            return
        }
        // Single-field query (no composite index). Sort client-side.
        listener = collection
            .whereField("userId", isEqualTo: uid)
            .limit(to: 120)
            .addSnapshotListener { [weak self] snap, error in
                guard let self else { return }
                Task { @MainActor in
                    if let error {
                        self.loadError = error.localizedDescription
                        #if DEBUG
                        print("[NotificationService] listen: \(error)")
                        #endif
                        return
                    }
                    let items = (snap?.documents.compactMap { Self.parse($0) } ?? [])
                        .sorted { $0.createdAt > $1.createdAt }
                    self.notifications = Array(items.prefix(80))
                    self.unreadCount = self.notifications.filter { !$0.isRead }.count
                    self.loadError = nil
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    func refresh() async {
        guard let uid = Auth.auth().currentUser?.uid else {
            notifications = []
            unreadCount = 0
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            // Avoid composite-index requirement on (userId, createdAt).
            let snap = try await collection
                .whereField("userId", isEqualTo: uid)
                .limit(to: 120)
                .getDocuments()
            notifications = snap.documents
                .compactMap { Self.parse($0) }
                .sorted { $0.createdAt > $1.createdAt }
            unreadCount = notifications.filter { !$0.isRead }.count
            loadError = nil
        } catch {
            loadError = error.localizedDescription
            #if DEBUG
            print("[NotificationService] refresh: \(error)")
            #endif
        }
    }

    func markRead(_ notification: AppNotification) async {
        guard !notification.isRead else { return }
        do {
            try await collection.document(notification.id).updateData(["read": true])
            if let idx = notifications.firstIndex(where: { $0.id == notification.id }) {
                notifications[idx].isRead = true
                unreadCount = notifications.filter { !$0.isRead }.count
            }
        } catch {
            #if DEBUG
            print("[NotificationService] markRead: \(error)")
            #endif
        }
    }

    func markAllRead() async {
        let unread = notifications.filter { !$0.isRead }
        guard !unread.isEmpty else { return }
        for item in unread {
            try? await collection.document(item.id).updateData(["read": true])
        }
        notifications = notifications.map {
            var copy = $0
            copy.isRead = true
            return copy
        }
        unreadCount = 0
    }

    private static func parse(_ doc: QueryDocumentSnapshot) -> AppNotification? {
        let d = doc.data()
        var payload: [String: String] = [:]
        for (key, value) in d {
            guard key.hasPrefix("data_") else { continue }
            if let str = value as? String {
                payload[String(key.dropFirst(5))] = str
            } else if let num = value as? NSNumber {
                payload[String(key.dropFirst(5))] = num.stringValue
            }
        }
        return AppNotification(
            id: d["id"] as? String ?? doc.documentID,
            userId: d["userId"] as? String ?? "",
            type: d["type"] as? String ?? "",
            title: d["title"] as? String ?? "Notification",
            body: d["body"] as? String ?? "",
            createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
            isRead: d["read"] as? Bool ?? false,
            data: payload
        )
    }
}
