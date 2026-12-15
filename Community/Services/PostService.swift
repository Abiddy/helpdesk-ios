//
//  PostService.swift
//  Helpdecks
//

import Foundation
import UIKit
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

@MainActor
class PostService: ObservableObject {
    private let db = Firestore.firestore()
    private var postsCollection: CollectionReference { db.collection("posts") }
    private let maxPostImages = 6

    // MARK: - Create

    /// Profile-first create: ONE post document owned by the author, optionally
    /// linked to a single group. `circleId`/`circleName` mirror that link for older clients.
    func createPost(
        linkedCircles: [LinkedCircle],
        title: String,
        body: String,
        imageURL: String? = nil,
        imageURLs: [String] = [],
        imageDataList: [Data] = [],
        helpKind: HelpPostKind = .get
    ) async throws -> Post {
        guard let user = Auth.auth().currentUser else { throw PostError.notAuthenticated }
        let hasText = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasImages = !imageDataList.isEmpty || !imageURLs.isEmpty || !(imageURL?.isEmpty ?? true)
        guard hasText || hasImages else { throw PostError.emptyContent }
        if hasText {
            try ContentFilter.validate(title, body)
        }

        let userDoc = try await db.collection("users").document(user.uid).getDocument()
        let userName = userDoc.data()?["name"] as? String ?? "Unknown"
        let userUsername = userDoc.data()?["username"] as? String
        let userPic = userDoc.data()?["profilePictureURL"] as? String

        // At most one linked group for the new “Link group” flow.
        let linked = Array(linkedCircles.prefix(1))
        let postId = UUID().uuidString

        var uploaded = imageURLs.filter { !$0.isEmpty }
        if let imageURL, !imageURL.isEmpty, uploaded.isEmpty {
            uploaded = [imageURL]
        }
        if !imageDataList.isEmpty {
            uploaded = try await uploadPostImages(
                dataItems: Array(imageDataList.prefix(maxPostImages)),
                postId: postId,
                authorId: user.uid
            )
        }

        let post = Post(
            id: postId,
            circleId: linked.first?.id ?? "",
            circleName: linked.first?.name ?? "",
            authorId: user.uid,
            authorName: userName,
            authorUsername: userUsername,
            authorProfilePic: userPic,
            helpKind: helpKind.rawValue,
            title: title,
            body: body,
            imageURL: uploaded.first,
            imageURLs: uploaded,
            linkedCircleIds: linked.map(\.id),
            linkedCircleNames: linked.map(\.name)
        )

        let data: [String: Any] = [
            "id": post.id,
            "circleId": post.circleId,
            "circleName": post.circleName,
            "linkedCircleIds": post.linkedCircleIds,
            "linkedCircleNames": post.linkedCircleNames,
            "authorId": post.authorId,
            "authorName": post.authorName,
            "authorUsername": post.authorUsername as Any,
            "authorProfilePic": post.authorProfilePic as Any,
            "helpKind": post.helpKind,
            "title": post.title,
            "body": post.body,
            "imageURL": post.imageURL as Any,
            "imageURLs": post.imageURLs,
            "likes": post.likes,
            "boosts": post.boosts,
            "commentCount": post.commentCount,
            "shareCount": post.shareCount,
            "timestamp": Timestamp(date: post.timestamp)
        ]

        try await postsCollection.document(post.id).setData(data)
        return post
    }

    /// Uploads JPEG post images under `postImages/{uid}/{postId}/`.
    func uploadPostImages(dataItems: [Data], postId: String, authorId: String) async throws -> [String] {
        var urls: [String] = []
        let storage = FirebaseAppStorage.storage
        for (index, raw) in dataItems.enumerated() {
            guard let jpeg = Self.jpegData(from: raw) else { continue }
            let ref = storage.reference().child("postImages/\(authorId)/\(postId)/\(index).jpg")
            let meta = StorageMetadata()
            meta.contentType = "image/jpeg"
            _ = try await ref.putDataAsync(jpeg, metadata: meta)
            let url = try await downloadURLWithRetry(ref)
            urls.append(url.absoluteString)
        }
        return urls
    }

    private static func jpegData(from data: Data) -> Data? {
        if let image = UIImage(data: data) {
            return image.jpegData(compressionQuality: 0.82)
        }
        return data.isEmpty ? nil : data
    }

    private func downloadURLWithRetry(_ ref: StorageReference, attempts: Int = 4) async throws -> URL {
        var lastError: Error?
        for i in 0..<attempts {
            do {
                return try await ref.downloadURL()
            } catch {
                lastError = error
                try? await Task.sleep(nanoseconds: UInt64(150_000_000 * (i + 1)))
            }
        }
        throw lastError ?? PostError.uploadFailed
    }

    /// Backwards-compatible single-group create (legacy composers).
    func createPost(
        circleId: String,
        circleName: String,
        title: String,
        body: String,
        imageURL: String? = nil,
        helpKind: HelpPostKind = .get,
        shareId: String? = nil
    ) async throws -> Post {
        let linked = circleId.isEmpty && circleName.isEmpty
            ? [LinkedCircle]()
            : [LinkedCircle(id: circleId, name: circleName)]
        let post = try await createPost(
            linkedCircles: linked,
            title: title,
            body: body,
            imageURL: imageURL,
            helpKind: helpKind
        )
        if let shareId, !shareId.isEmpty {
            post.shareId = shareId
            try await postsCollection.document(post.id).updateData(["shareId": shareId])
        }
        return post
    }

    /// Updates a single-doc post's linked groups (+ legacy shim) in one write.
    func updateLinkedGroups(post: Post, linkedCircles: [LinkedCircle]) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        guard post.authorId == uid else { throw PostError.permissionDenied }

        let linked = Array(linkedCircles.prefix(1))
        let ids = linked.map(\.id)
        let names = linked.map(\.name)
        try await postsCollection.document(post.id).updateData([
            "linkedCircleIds": ids,
            "linkedCircleNames": names,
            "circleId": ids.first ?? "",
            "circleName": names.first ?? ""
        ])
        post.linkedCircleIds = ids
        post.linkedCircleNames = names
        post.circleId = ids.first ?? ""
        post.circleName = names.first ?? ""
    }

    // MARK: - Read

    /// Home feed: posts from everyone — people you follow and people you don't.
    /// The Following tab filters this list client-side by followed authors.
    func fetchFeed(joinedCircleIds: [String] = [], followingUserIds: [String] = [], limit: Int = 50) async throws -> [Post] {
        let snapshot = try await postsCollection
            .order(by: "timestamp", descending: true)
            .limit(to: limit)
            .getDocuments()

        let allPosts = snapshot.documents
            .compactMap { postFromDocument($0) }
            .filter { $0.isHidden != true }
        return await hydrateAuthorUsernames(Self.rankForFeed(Self.dedupeCrossPosts(allPosts)))
    }

    func fetchCirclePosts(circleId: String, circleName: String, limit: Int = 50) async throws -> [Post] {
        async let linkedSnapshot = postsCollection
            .whereField("linkedCircleIds", arrayContains: circleId)
            .getDocuments()
        async let legacySnapshot = postsCollection
            .whereField("circleName", isEqualTo: circleName)
            .getDocuments()

        let (linked, legacy) = try await (linkedSnapshot, legacySnapshot)
        var byId: [String: Post] = [:]
        for doc in linked.documents + legacy.documents {
            if let post = postFromDocument(doc) {
                byId[post.id] = post
            }
        }
        return Array(
            Self.rankForFeed(
                byId.values.filter { $0.isHidden != true }
            )
            .prefix(limit)
        )
    }

    /// Backwards-compatible name-only circle feed.
    func fetchCirclePosts(circleName: String, limit: Int = 50) async throws -> [Post] {
        let snapshot = try await postsCollection
            .whereField("circleName", isEqualTo: circleName)
            .getDocuments()

        return Self.rankForFeed(
            snapshot.documents
                .compactMap { postFromDocument($0) }
                .filter { $0.isHidden != true }
        )
    }

    /// Explore feed: posts from all groups, ranked by boosts + recency.
    func fetchExplorePosts(limit: Int = 50) async throws -> [Post] {
        let snapshot = try await postsCollection
            .order(by: "timestamp", descending: true)
            .limit(to: limit)
            .getDocuments()

        let posts = snapshot.documents
            .compactMap { postFromDocument($0) }
            .filter { $0.isHidden != true }
        return await hydrateAuthorUsernames(Self.rankForFeed(Self.dedupeCrossPosts(posts)))
    }

    // MARK: - Like / Unlike

    func toggleLike(postId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }

        let ref = postsCollection.document(postId)
        let doc = try await ref.getDocument()
        let likes = doc.data()?["likes"] as? [String] ?? []

        if likes.contains(userId) {
            try await ref.updateData(["likes": FieldValue.arrayRemove([userId])])
        } else {
            try await ref.updateData(["likes": FieldValue.arrayUnion([userId])])
            // Tell the author (once per liker — fixed id means a re-like doesn't spam them).
            let data = doc.data() ?? [:]
            await notifyPostAuthor(
                notificationId: "like_\(postId)_\(userId)",
                authorId: data["authorId"] as? String ?? "",
                actorId: userId,
                type: "like",
                verb: "liked your post",
                body: Self.snippet(data),
                postId: postId
            )
        }
    }

    // MARK: - Boost (Ask posts)

    /// Toggle boost on an Ask post. More boosts raise feed rank so more people see it.
    func toggleBoost(postId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }

        let ref = postsCollection.document(postId)
        let doc = try await ref.getDocument()
        guard doc.exists else { throw PostError.notFound }
        let helpKind = doc.data()?["helpKind"] as? String ?? HelpPostKind.get.rawValue
        guard helpKind == HelpPostKind.get.rawValue else {
            throw PostError.boostAskOnly
        }

        let boosts = doc.data()?["boosts"] as? [String] ?? []
        if boosts.contains(userId) {
            try await ref.updateData(["boosts": FieldValue.arrayRemove([userId])])
        } else {
            try await ref.updateData(["boosts": FieldValue.arrayUnion([userId])])
        }
    }

    // MARK: - Comments

    func addComment(postId: String, text: String) async throws -> Comment {
        guard let user = Auth.auth().currentUser else { throw PostError.notAuthenticated }
        try ContentFilter.validate(text)

        let userDoc = try await db.collection("users").document(user.uid).getDocument()
        let userName = userDoc.data()?["name"] as? String ?? "Unknown"
        let userPic = userDoc.data()?["profilePictureURL"] as? String

        let comment = Comment(
            postId: postId,
            authorId: user.uid,
            authorName: userName,
            authorProfilePic: userPic,
            text: text
        )

        let data: [String: Any] = [
            "id": comment.id,
            "postId": comment.postId,
            "authorId": comment.authorId,
            "authorName": comment.authorName,
            "authorProfilePic": comment.authorProfilePic as Any,
            "text": comment.text,
            "timestamp": Timestamp(date: comment.timestamp)
        ]

        try await postsCollection.document(postId)
            .collection("comments").document(comment.id).setData(data)

        try await postsCollection.document(postId)
            .updateData(["commentCount": FieldValue.increment(Int64(1))])

        if let postDoc = try? await postsCollection.document(postId).getDocument() {
            await notifyPostAuthor(
                notificationId: UUID().uuidString,
                authorId: postDoc.data()?["authorId"] as? String ?? "",
                actorId: user.uid,
                type: "comment",
                verb: "commented on your post",
                body: String(text.prefix(120)),
                postId: postId
            )
        }

        return comment
    }

    // MARK: - Activity notifications (likes & comments)

    /// Best-effort: never blocks or fails the like/comment itself.
    private func notifyPostAuthor(
        notificationId: String,
        authorId: String,
        actorId: String,
        type: String,
        verb: String,
        body: String,
        postId: String
    ) async {
        guard !authorId.isEmpty, authorId != actorId else { return }
        let actorDoc = try? await db.collection("users").document(actorId).getDocument()
        let username = (actorDoc?.data()?["username"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        let name = actorDoc?.data()?["name"] as? String ?? "Someone"
        let who = username.isEmpty ? name : "@\(username)"
        let notif: [String: Any] = [
            "id": notificationId,
            "userId": authorId,
            "type": type,
            "title": "\(who) \(verb)",
            "body": body,
            "createdAt": Timestamp(date: Date()),
            "read": false,
            "data_postId": postId,
            "data_actorId": actorId,
        ]
        try? await db.collection("notifications").document(notificationId).setData(notif)
    }

    private static func snippet(_ data: [String: Any]) -> String {
        let title = (data["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let body = (data["body"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let text = title.isEmpty ? body : title
        return text.count > 90 ? String(text.prefix(90)) + "…" : text
    }

    func fetchComments(postId: String) async throws -> [Comment] {
        let snapshot = try await postsCollection.document(postId)
            .collection("comments")
            .order(by: "timestamp", descending: false)
            .getDocuments()

        return snapshot.documents.compactMap { doc in
            let d = doc.data()
            return Comment(
                id: d["id"] as? String ?? doc.documentID,
                postId: d["postId"] as? String ?? postId,
                authorId: d["authorId"] as? String ?? "",
                authorName: d["authorName"] as? String ?? "Unknown",
                authorProfilePic: d["authorProfilePic"] as? String,
                text: d["text"] as? String ?? "",
                timestamp: (d["timestamp"] as? Timestamp)?.dateValue() ?? Date()
            )
        }
    }

    func incrementShareCount(postId: String) async throws {
        try await postsCollection.document(postId)
            .updateData(["shareCount": FieldValue.increment(Int64(1))])
    }

    func fetchPostsAuthoredBy(userId: String, limit: Int = 50) async throws -> [Post] {
        let snapshot = try await postsCollection
            .whereField("authorId", isEqualTo: userId)
            .getDocuments()

        let posts = snapshot.documents
            .compactMap { postFromDocument($0) }
            .filter { $0.isHidden != true }
            .sorted { $0.timestamp > $1.timestamp }
        return await hydrateAuthorUsernames(Array(Self.dedupeCrossPosts(posts).prefix(limit)))
    }

    // MARK: - Delete

    /// Deletes a post and any sibling copies from a multi-group compose.
    func deletePost(_ post: Post) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        guard post.authorId == uid else { throw PostError.permissionDenied }

        for postId in post.allPostIds {
            let ref = postsCollection.document(postId)
            let comments = try await ref.collection("comments").limit(to: 300).getDocuments()
            let batch = db.batch()
            for comment in comments.documents {
                batch.deleteDocument(comment.reference)
            }
            batch.deleteDocument(ref)
            try await batch.commit()
        }
    }

    /// Loads posts by document ID. Missing or deleted posts are omitted.
    func fetchPosts(ids: [String]) async throws -> [Post] {
        let uniqueIds = Array(Set(ids.filter { !$0.isEmpty }))
        guard !uniqueIds.isEmpty else { return [] }

        var fetched: [Post] = []
        var index = 0
        while index < uniqueIds.count {
            let end = min(index + 10, uniqueIds.count)
            let chunk = Array(uniqueIds[index..<end])
            let snapshot = try await postsCollection
                .whereField(FieldPath.documentID(), in: chunk)
                .getDocuments()
            fetched.append(contentsOf: snapshot.documents.compactMap { postFromDocument($0) })
            index = end
        }

        return fetched.sorted { $0.timestamp > $1.timestamp }
    }

    // MARK: - Helpers

    private func postFromDocument(_ doc: QueryDocumentSnapshot) -> Post? {
        postFromData(doc.data(), documentID: doc.documentID)
    }

    private func postFromData(_ d: [String: Any], documentID: String) -> Post {
        let helpRaw = d["helpKind"] as? String ?? HelpPostKind.get.rawValue
        return Post(
            id: d["id"] as? String ?? documentID,
            circleId: d["circleId"] as? String ?? d["groupId"] as? String ?? "",
            circleName: d["circleName"] as? String ?? d["groupCategory"] as? String ?? "",
            authorId: d["authorId"] as? String ?? "",
            authorName: d["authorName"] as? String ?? "Unknown",
            authorUsername: d["authorUsername"] as? String,
            authorProfilePic: d["authorProfilePic"] as? String,
            helpKind: helpRaw,
            title: d["title"] as? String ?? "",
            body: d["body"] as? String ?? "",
            imageURL: d["imageURL"] as? String,
            imageURLs: d["imageURLs"] as? [String] ?? [],
            likes: d["likes"] as? [String] ?? [],
            boosts: d["boosts"] as? [String] ?? [],
            commentCount: d["commentCount"] as? Int ?? 0,
            shareCount: d["shareCount"] as? Int ?? 0,
            timestamp: (d["timestamp"] as? Timestamp)?.dateValue() ?? Date(),
            shareId: d["shareId"] as? String,
            isHidden: d["isHidden"] as? Bool ?? false,
            linkedCircleIds: d["linkedCircleIds"] as? [String] ?? [],
            linkedCircleNames: d["linkedCircleNames"] as? [String] ?? []
        )
    }

    /// One card per multi-group compose; merges group badges onto the kept post.
    static func dedupeCrossPosts(_ posts: [Post]) -> [Post] {
        func groupKey(for post: Post) -> String {
            if let shareId = post.shareId?.trimmingCharacters(in: .whitespacesAndNewlines), !shareId.isEmpty {
                return "share:\(shareId)"
            }
            // Legacy multi-group posts: same author + title + body.
            return "legacy:\(post.authorId)|\(post.title)|\(post.body)"
        }

        var buckets: [String: [Post]] = [:]
        var order: [String] = []
        for post in posts {
            let key = groupKey(for: post)
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = []
            }
            buckets[key]?.append(post)
        }

        return order.compactMap { key -> Post? in
            guard let bucket = buckets[key], let primary = bucket.first else { return nil }
            var names: [String] = []
            var siblingIds: [String] = []
            for item in bucket {
                let name = item.circleName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty,
                   !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
                    names.append(name)
                }
                if item.id != primary.id {
                    siblingIds.append(item.id)
                }
            }
            if let first = names.first {
                primary.circleName = first
            }
            primary.siblingCircleNames = Array(names.dropFirst())
            primary.siblingPostIds = siblingIds
            // Keep the strongest boost set among copies of the same compose.
            if let richest = bucket.max(by: { $0.boosts.count < $1.boosts.count }) {
                primary.boosts = richest.boosts
            }
            return primary
        }
    }

    /// Boosts lift Ask posts in the feed (each boost ≈ 6 hours of “newness”).
    static func rankForFeed(_ posts: [Post]) -> [Post] {
        posts.sorted { $0.feedRankScore > $1.feedRankScore }
    }

    /// Feed cards store a snapshot username; refresh from live `users` docs so profile and feed match.
    private func hydrateAuthorUsernames(_ posts: [Post]) async -> [Post] {
        let authorIds = Array(Set(posts.map(\.authorId).filter { !$0.isEmpty }))
        guard !authorIds.isEmpty else { return posts }

        var usernames: [String: String] = [:]
        var names: [String: String] = [:]
        var pics: [String: String] = [:]

        for chunkStart in stride(from: 0, to: authorIds.count, by: 10) {
            let end = min(chunkStart + 10, authorIds.count)
            let chunk = Array(authorIds[chunkStart..<end])
            do {
                let snapshot = try await db.collection("users")
                    .whereField(FieldPath.documentID(), in: chunk)
                    .getDocuments()
                for doc in snapshot.documents {
                    let data = doc.data()
                    if let username = data["username"] as? String, !username.isEmpty {
                        usernames[doc.documentID] = username
                    }
                    if let name = data["name"] as? String, !name.isEmpty {
                        names[doc.documentID] = name
                    }
                    if let pic = data["profilePictureURL"] as? String, !pic.isEmpty {
                        pics[doc.documentID] = pic
                    }
                }
            } catch {
                #if DEBUG
                print("[PostService] hydrateAuthorUsernames error: \(error)")
                #endif
            }
        }

        for post in posts {
            if let username = usernames[post.authorId] {
                post.authorUsername = username
            }
            if let name = names[post.authorId] {
                post.authorName = name
            }
            if let pic = pics[post.authorId] {
                post.authorProfilePic = pic
            }
        }
        return posts
    }
}

/// Resolves joined-circle keys stored as names, ids, or legacy short tokens (e.g. `tech` vs `circle_tech`).
enum CircleJoinFilter {
    static func normalizedKeys(from joinedCircleIds: [String]) -> Set<String> {
        var keys = Set<String>()
        for raw in joinedCircleIds {
            keys.formUnion(expandedKeys(for: raw))
        }
        return keys
    }

    static func postMatchesJoined(_ post: Post, joinedKeys: Set<String>) -> Bool {
        if !joinedKeys.isDisjoint(with: expandedKeys(for: post.circleId)) { return true }
        if !joinedKeys.isDisjoint(with: expandedKeys(for: post.circleName)) { return true }
        // Profile-first posts: any linked group the user joined counts.
        for linked in post.effectiveLinkedCircles {
            if !joinedKeys.isDisjoint(with: expandedKeys(for: linked.id)) { return true }
            if !joinedKeys.isDisjoint(with: expandedKeys(for: linked.name)) { return true }
        }
        return false
    }

    private static func expandedKeys(for raw: String) -> Set<String> {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lower.isEmpty else { return [] }

        var keys: Set<String> = [lower]

        if lower.hasPrefix("circle_") {
            let suffix = String(lower.dropFirst("circle_".count))
            keys.insert(suffix.replacingOccurrences(of: "_", with: " "))

            if suffix.hasPrefix("country_") {
                keys.insert(String(suffix.dropFirst("country_".count)))
            } else if let underscore = suffix.firstIndex(of: "_") {
                let place = String(suffix[suffix.index(after: underscore)...])
                keys.insert(place.replacingOccurrences(of: "_", with: " "))
            } else {
                keys.insert(suffix)
            }
        } else {
            keys.insert("circle_\(lower.replacingOccurrences(of: " ", with: "_"))")
        }

        return keys
    }
}

enum PostError: LocalizedError {
    case notAuthenticated
    case permissionDenied
    case emptyContent
    case uploadFailed
    case notFound
    case boostAskOnly

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "You must be signed in."
        case .permissionDenied: return "You don't have permission for this action."
        case .emptyContent: return "Add text or an image to post."
        case .uploadFailed: return "Couldn't upload images. Try again."
        case .notFound: return "This post is no longer available."
        case .boostAskOnly: return "Only Ask posts can be boosted."
        }
    }
}
