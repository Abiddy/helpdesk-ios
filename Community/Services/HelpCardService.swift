//
//  HelpCardService.swift
//  Helpdecks
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import CoreLocation

@MainActor
class HelpCardService: ObservableObject {
    private let db = Firestore.firestore()
    private var cardsCollection: CollectionReference { db.collection("helpCards") }

    // MARK: - Create

    func createCard(
        title: String,
        description: String,
        helpKind: HelpPostKind = .get,
        urgency: HelpCardUrgency,
        keywords: [String] = [],
        latitude: Double?,
        longitude: Double?,
        locationName: String?,
        circleId: String?,
        imageData: Data?
    ) async throws -> HelpCard {
        guard let user = Auth.auth().currentUser else { throw PostError.notAuthenticated }
        try ContentFilter.validate(title, description)

        let userDoc = try await db.collection("users").document(user.uid).getDocument()
        let userName = userDoc.data()?["name"] as? String ?? "Unknown"
        let userUsername = userDoc.data()?["username"] as? String
        let userPic = userDoc.data()?["profilePictureURL"] as? String

        var expiresAt: Date? = nil
        if urgency == .urgent {
            expiresAt = Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: Date())
        }

        let cleanedKeywords = Array(
            keywords
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .prefix(HelpKeywordCatalog.maxKeywords)
        )
        let primarySkill = cleanedKeywords.first(where: { raw in
            HelpCardSkill.allCases.contains { $0.rawValue.caseInsensitiveCompare(raw) == .orderedSame }
        }) ?? HelpCardSkill.other.rawValue

        let hasCoords = latitude != nil && longitude != nil
        let card = HelpCard(
            authorId: user.uid,
            authorName: userName,
            authorUsername: userUsername,
            authorProfilePic: userPic,
            title: title,
            cardDescription: description,
            skill: primarySkill,
            keywords: cleanedKeywords,
            helpKind: helpKind.rawValue,
            urgency: urgency.rawValue,
            isRemote: !hasCoords,
            latitude: latitude,
            longitude: longitude,
            locationName: locationName,
            imageURL: nil,
            circleId: circleId,
            expiresAt: expiresAt
        )

        var uploadedURL: String?
        if let imageData, !imageData.isEmpty {
            uploadedURL = try await uploadHelpCardImage(data: imageData, cardId: card.id)
        }

        let data: [String: Any] = [
            "id": card.id,
            "authorId": card.authorId,
            "authorName": card.authorName,
            "authorUsername": card.authorUsername as Any,
            "authorProfilePic": card.authorProfilePic as Any,
            "title": card.title,
            "cardDescription": card.cardDescription,
            "skill": card.skill,
            "keywords": card.keywords,
            "helpKind": card.helpKind,
            "urgency": card.urgency,
            "isRemote": card.isRemote,
            "latitude": card.latitude as Any,
            "longitude": card.longitude as Any,
            "locationName": card.locationName as Any,
            "imageURL": uploadedURL as Any,
            "circleId": card.circleId as Any,
            "status": card.status,
            "swipedRightUserIds": card.swipedRightUserIds,
            "swipedLeftUserIds": card.swipedLeftUserIds,
            "timestamp": Timestamp(date: card.timestamp),
            "expiresAt": card.expiresAt.map { Timestamp(date: $0) } as Any
        ]

        try await cardsCollection.document(card.id).setData(data)
        if let uploadedURL {
            card.imageURL = uploadedURL
        }
        return card
    }

    private func uploadHelpCardImage(data: Data, cardId: String) async throws -> String {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        let storage = FirebaseAppStorage.storage
        // Path includes author uid so Storage rules can restrict writes to the owner.
        let ref = storage.reference().child("helpCardImages/\(userId)/\(cardId).jpg")
        let meta = StorageMetadata()
        meta.contentType = "image/jpeg"
        _ = try await ref.putDataAsync(data, metadata: meta)
        let url = try await downloadURLAfterUpload(ref)
        return url.absoluteString
    }

    private func downloadURLAfterUpload(_ ref: StorageReference) async throws -> URL {
        let maxAttempts = 6
        var lastError: Error?
        for attempt in 0..<maxAttempts {
            do {
                return try await ref.downloadURL()
            } catch {
                lastError = error
                let ns = error as NSError
                let notFound = ns.domain == StorageErrorDomain && ns.code == StorageErrorCode.objectNotFound.rawValue
                if notFound && attempt < maxAttempts - 1 {
                    try await Task.sleep(nanoseconds: 350_000_000)
                    continue
                }
                throw error
            }
        }
        throw lastError ?? URLError(.cannotDecodeContentData)
    }

    // MARK: - Fetch

    func fetchCards(limit: Int = 100) async throws -> [HelpCard] {
        let snapshot = try await cardsCollection
            .whereField("status", isEqualTo: HelpCardStatus.open.rawValue)
            .getDocuments()

        return snapshot.documents
            .compactMap { cardFromDocument($0) }
            .filter { !$0.isHidden }
            .sorted { $0.timestamp > $1.timestamp }
    }

    /// All help cards created by a user (any status), newest first. Single-field query for `authorId` only.
    func fetchCardsAuthoredBy(userId: String) async throws -> [HelpCard] {
        let snapshot = try await cardsCollection
            .whereField("authorId", isEqualTo: userId)
            .getDocuments()
        return snapshot.documents
            .compactMap { cardFromDocument($0) }
            .filter { !$0.isHidden }
            .sorted { $0.timestamp > $1.timestamp }
    }

    /// Urgent cards for a specific circle.
    func fetchUrgentCards(circleId: String) async throws -> [HelpCard] {
        let userId = Auth.auth().currentUser?.uid ?? ""
        let allCards = try await fetchCards(limit: 200)

        let now = Date()
        return allCards.filter { card in
            card.circleId == circleId &&
            card.urgency == HelpCardUrgency.urgent.rawValue &&
            card.authorId != userId &&
            !card.swipedRightUserIds.contains(userId) &&
            !card.swipedLeftUserIds.contains(userId) &&
            (card.expiresAt == nil || card.expiresAt! > now)
        }
    }

    /// All cards for a specific circle (not just urgent).
    func fetchCircleCards(circleId: String) async throws -> [HelpCard] {
        let userId = Auth.auth().currentUser?.uid ?? ""
        let allCards = try await fetchCards(limit: 200)

        return allCards.filter { card in
            card.circleId == circleId &&
            card.authorId != userId &&
            !card.swipedRightUserIds.contains(userId) &&
            !card.swipedLeftUserIds.contains(userId)
        }
    }

    /// Cards for HelpDeck: not swiped, optionally within `maxDistanceMiles` of `userLocation` (remote cards always pass).
    func fetchCardsForDeck(
        maxDistanceMiles: Double,
        userLocation: CLLocation?,
        limit: Int = 150
    ) async throws -> [HelpCard] {
        let userId = Auth.auth().currentUser?.uid ?? ""
        let allCards = try await fetchCards(limit: limit)

        let base = allCards.filter { card in
            card.authorId != userId &&
            !card.swipedRightUserIds.contains(userId) &&
            !card.swipedLeftUserIds.contains(userId)
        }

        guard let userLoc = userLocation else { return base }

        return base.filter { card in
            if card.isRemote { return true }
            guard let lat = card.latitude, let lon = card.longitude else { return false }
            let cardLoc = CLLocation(latitude: lat, longitude: lon)
            let miles = userLoc.distance(from: cardLoc) / 1609.34
            return miles <= maxDistanceMiles
        }
    }

    // MARK: - Swipe actions

    func swipeRight(cardId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        try await cardsCollection.document(cardId)
            .updateData(["swipedRightUserIds": FieldValue.arrayUnion([userId])])
    }

    func swipeLeft(cardId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else { throw PostError.notAuthenticated }
        try await cardsCollection.document(cardId)
            .updateData(["swipedLeftUserIds": FieldValue.arrayUnion([userId])])
    }

    func countHelpsGiven(by userId: String) async throws -> Int {
        let snapshot = try await cardsCollection
            .whereField("swipedRightUserIds", arrayContains: userId)
            .getDocuments()
        return snapshot.documents.count
    }

    /// Help cards this user swiped right on (help given).
    func fetchHelpsGiven(by userId: String, limit: Int = 40) async throws -> [HelpCard] {
        let snapshot = try await cardsCollection
            .whereField("swipedRightUserIds", arrayContains: userId)
            .limit(to: limit)
            .getDocuments()
        return snapshot.documents.compactMap { cardFromDocument($0) }
            .filter { !$0.isHidden }
            .sorted { $0.timestamp > $1.timestamp }
    }

    // MARK: - Helpers

    private func cardFromDocument(_ doc: QueryDocumentSnapshot) -> HelpCard? {
        let d = doc.data()
        return HelpCard(
            id: d["id"] as? String ?? doc.documentID,
            authorId: d["authorId"] as? String ?? "",
            authorName: d["authorName"] as? String ?? "Unknown",
            authorUsername: d["authorUsername"] as? String,
            authorProfilePic: d["authorProfilePic"] as? String,
            title: d["title"] as? String ?? "",
            cardDescription: d["cardDescription"] as? String ?? "",
            skill: d["skill"] as? String ?? HelpCardSkill.other.rawValue,
            keywords: d["keywords"] as? [String] ?? [],
            helpKind: d["helpKind"] as? String ?? HelpPostKind.get.rawValue,
            urgency: d["urgency"] as? String ?? HelpCardUrgency.normal.rawValue,
            isRemote: d["isRemote"] as? Bool ?? false,
            latitude: d["latitude"] as? Double,
            longitude: d["longitude"] as? Double,
            locationName: d["locationName"] as? String,
            imageURL: d["imageURL"] as? String,
            circleId: d["circleId"] as? String ?? d["deckId"] as? String,
            status: d["status"] as? String ?? HelpCardStatus.open.rawValue,
            swipedRightUserIds: d["swipedRightUserIds"] as? [String] ?? [],
            swipedLeftUserIds: d["swipedLeftUserIds"] as? [String] ?? [],
            timestamp: (d["timestamp"] as? Timestamp)?.dateValue() ?? Date(),
            expiresAt: (d["expiresAt"] as? Timestamp)?.dateValue(),
            isHidden: d["isHidden"] as? Bool ?? false
        )
    }
}
