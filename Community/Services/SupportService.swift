//
//  SupportService.swift
//  Helpdecks
//
//  Support chat with the HelpDesk team. One thread per user: supportThreads/{uid}
//  with messages in supportThreads/{uid}/messages. Admins reply from the portal.
//  Quick answers (question bank) come from supportFaq, falling back to SupportFAQDefaults.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

struct SupportFAQ: Identifiable, Hashable {
    let id: String
    let topic: String
    let question: String
    let answer: String
    let order: Int
}

struct SupportMessage: Identifiable, Hashable {
    enum Sender: String { case user, admin }
    let id: String
    let text: String
    let sender: Sender
    let adminName: String?
    let createdAt: Date
}

@MainActor
final class SupportService: ObservableObject {
    @Published private(set) var messages: [SupportMessage] = []
    @Published private(set) var faq: [SupportFAQ] = SupportFAQDefaults.items
    /// True when the team has replied and the person hasn't opened the chat since (green dot on Home).
    @Published private(set) var hasUnreadReply = false

    private let db = Firestore.firestore()
    private var threadListener: ListenerRegistration?
    private var messagesListener: ListenerRegistration?

    private var uid: String? { Auth.auth().currentUser?.uid }
    private func threadRef(_ uid: String) -> DocumentReference {
        db.collection("supportThreads").document(uid)
    }

    var topics: [String] {
        var seen = Set<String>()
        let fromFaq = faq.sorted { $0.order < $1.order }.map(\.topic).filter { seen.insert($0).inserted }
        return fromFaq.isEmpty ? SupportFAQDefaults.topics : fromFaq
    }

    func questions(in topic: String) -> [SupportFAQ] {
        faq.filter { $0.topic == topic }.sorted { $0.order < $1.order }
    }

    /// Up to 3 questions whose words match what the person is typing.
    func suggestions(for text: String) -> [SupportFAQ] {
        let words = text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 3 }
        guard !words.isEmpty else { return [] }
        let scored = faq.map { item -> (SupportFAQ, Int) in
            let hay = (item.question + " " + item.answer).lowercased()
            return (item, words.filter { hay.contains($0) }.count)
        }
        return scored.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(3).map(\.0)
    }

    // MARK: - Listening

    /// Watches the thread summary for the unread dot. Call once after sign-in.
    func startWatchingThread() {
        guard let uid, threadListener == nil else { return }
        threadListener = threadRef(uid).addSnapshotListener { [weak self] snap, _ in
            let unread = snap?.data()?["unreadForUser"] as? Bool ?? false
            Task { @MainActor in self?.hasUnreadReply = unread }
        }
    }

    func stopAll() {
        threadListener?.remove(); threadListener = nil
        messagesListener?.remove(); messagesListener = nil
        messages = []
        hasUnreadReply = false
    }

    /// Opens the conversation: loads the question bank, listens to messages, clears the unread dot.
    func openChat() async {
        guard let uid else { return }
        await loadFAQ()
        messagesListener?.remove()
        messagesListener = threadRef(uid).collection("messages")
            .order(by: "createdAt")
            .addSnapshotListener { [weak self] snap, _ in
                let items: [SupportMessage] = snap?.documents.compactMap { doc in
                    let d = doc.data()
                    guard let text = d["text"] as? String else { return nil }
                    return SupportMessage(
                        id: doc.documentID,
                        text: text,
                        sender: SupportMessage.Sender(rawValue: d["sender"] as? String ?? "user") ?? .user,
                        adminName: d["adminName"] as? String,
                        createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                    )
                } ?? []
                Task { @MainActor in self?.messages = items }
            }
        await markRead()
    }

    func closeChat() {
        messagesListener?.remove(); messagesListener = nil
        Task { await markRead() }
    }

    private func loadFAQ() async {
        do {
            let snap = try await db.collection("supportFaq").getDocuments()
            let items: [SupportFAQ] = snap.documents.compactMap { doc in
                let d = doc.data()
                if d["active"] as? Bool == false { return nil }
                guard let q = d["question"] as? String, let a = d["answer"] as? String else { return nil }
                return SupportFAQ(
                    id: doc.documentID,
                    topic: d["topic"] as? String ?? "General",
                    question: q,
                    answer: a,
                    order: d["order"] as? Int ?? 999
                )
            }
            if !items.isEmpty { faq = items }
        } catch {
            // Keep the built-in question bank.
        }
    }

    private func markRead() async {
        guard let uid else { return }
        let ref = threadRef(uid)
        guard let snap = try? await ref.getDocument(), snap.exists else { return }
        if snap.data()?["unreadForUser"] as? Bool == true {
            try? await ref.updateData(["unreadForUser": false, "userId": uid])
        }
        hasUnreadReply = false
    }

    // MARK: - Sending

    /// Sends a message to the HelpDesk team (shows in the admin portal's Support inbox).
    func send(_ raw: String) async throws {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let uid, !text.isEmpty else { return }
        let ref = threadRef(uid)
        let snap = try await ref.getDocument()

        var summary: [String: Any] = [
            "userId": uid,
            "needsHuman": true,
            "lastMessage": String(text.prefix(200)),
            "lastSender": "user",
            "lastMessageAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
            "unreadForAdmin": FieldValue.increment(Int64(1)),
        ]
        if !snap.exists {
            let user = try? await db.collection("users").document(uid).getDocument()
            summary["status"] = "open"
            summary["createdAt"] = FieldValue.serverTimestamp()
            summary["userName"] = user?.data()?["name"] as? String ?? ""
            summary["userHandle"] = user?.data()?["username"] as? String ?? ""
            summary["userPic"] = user?.data()?["profilePictureURL"] as? String ?? ""
            summary["unreadForUser"] = false
            try await ref.setData(summary)
        } else {
            try await ref.updateData(summary)
        }

        let msgRef = ref.collection("messages").document()
        try await msgRef.setData([
            "id": msgRef.documentID,
            "text": String(text.prefix(4000)),
            "sender": "user",
            "createdAt": FieldValue.serverTimestamp(),
        ])
    }
}
