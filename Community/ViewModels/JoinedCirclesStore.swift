//
//  JoinedCirclesStore.swift
//  Helpdecks
//

import Foundation
import SwiftUI
import FirebaseAuth
import FirebaseFirestore

@MainActor
class JoinedCirclesStore: ObservableObject {
    @Published var joinedCircleIds: Set<String>

    private let localKey = "joinedCircleIds"
    private let db = Firestore.firestore()
    private let circleService = CircleService()

    init() {
        let raw = UserDefaults.standard.stringArray(forKey: localKey) ?? []
        self.joinedCircleIds = Set(raw)
        // Default interest circle ids (same stable Firestore document ids).
        // Catalog content itself is loaded from Firestore elsewhere.
        if joinedCircleIds.isEmpty {
            joinedCircleIds = [
                "circle_classified", // Buy & Sell
                "circle_medical",
                "circle_business",
            ]
            saveLocal()
        }
    }

    func isJoined(_ circleId: String) -> Bool {
        joinedCircleIds.contains(normalizedCircleId(circleId))
    }

    func toggle(_ circleId: String) {
        let key = normalizedCircleId(circleId)
        let joining = !joinedCircleIds.contains(key)
        if joining {
            joinedCircleIds.insert(key)
        } else {
            joinedCircleIds.remove(key)
        }
        saveLocal()
        Task {
            await syncToFirestore()
            // Keep circles.memberIds / followerCount in sync so Explore counts stay real.
            do {
                if joining {
                    try await circleService.joinCircle(circleId: key)
                } else {
                    try await circleService.leaveCircle(circleId: key)
                }
            } catch {
                #if DEBUG
                print("[JoinedCirclesStore] toggle circle membership error: \(error)")
                #endif
            }
        }
    }

    func setJoined(_ circleId: String, _ joined: Bool) {
        let key = normalizedCircleId(circleId)
        let currentlyJoined = joinedCircleIds.contains(key)
        guard currentlyJoined != joined else {
            Task { await syncToFirestore() }
            return
        }
        if joined {
            joinedCircleIds.insert(key)
        } else {
            joinedCircleIds.remove(key)
        }
        saveLocal()
        Task {
            await syncToFirestore()
            do {
                if joined {
                    try await circleService.joinCircle(circleId: key)
                } else {
                    try await circleService.leaveCircle(circleId: key)
                }
            } catch {
                #if DEBUG
                print("[JoinedCirclesStore] setJoined circle membership error: \(error)")
                #endif
            }
        }
    }

    func loadFromFirestore() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        do {
            let doc = try await db.collection("users").document(uid).getDocument()
            if let ids = doc.data()?["joinedCircleIds"] as? [String], !ids.isEmpty {
                joinedCircleIds = Set(ids.map { normalizedCircleId($0) })
                saveLocal()
            } else {
                await syncToFirestore()
            }
        } catch {
            #if DEBUG
            print("[JoinedCirclesStore] loadFromFirestore error: \(error)")
            #endif
        }
    }

    private func syncToFirestore() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        try? await db.collection("users").document(uid)
            .updateData(["joinedCircleIds": Array(joinedCircleIds)])
    }

    private func saveLocal() {
        UserDefaults.standard.set(Array(joinedCircleIds), forKey: localKey)
    }

    private func normalizedCircleId(_ circleId: String) -> String {
        circleId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
