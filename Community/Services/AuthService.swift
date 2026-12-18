//
//  AuthService.swift
//  HelpDeskCommunity
//
//  Created on Feb 12, 2026.
//

import Foundation
import UIKit
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import FirebaseStorage
import GoogleSignIn

// MARK: - User-friendly error messages for Firebase Auth
private func authErrorMessage(for error: Error) -> String {
    let nsError = error as NSError
    // Firebase Auth error domain
    if nsError.domain == AuthErrorDomain,
       let authErrorCode = AuthErrorCode(_bridgedNSError: nsError) {
        switch authErrorCode.code {
        case .operationNotAllowed:
            return "Email sign-up is not enabled. Enable 'Email/Password' in Firebase Console → Authentication → Sign-in method."
        case .invalidEmail:
            return "Please enter a valid email address."
        case .invalidCredential:
            return "Invalid username or password."
        case .emailAlreadyInUse:
            return "This email is already registered. Try signing in."
        case .weakPassword:
            return "Password is too weak. Use at least 6 characters."
        case .networkError:
            return "No internet connection. Check your network and try again."
        case .tooManyRequests:
            return "Too many attempts. Please try again later."
        case .requiresRecentLogin:
            return "For security, sign out and sign in again, then try once more."
        default:
            break
        }
    }
    // Firestore errors
    if nsError.domain == "FIRFirestoreErrorDomain" {
        return "Server error saving profile. Check that Firestore is set up and your rules allow writes."
    }
    // If Firebase returns the generic "internal error", show a helpful fallback
    if nsError.localizedDescription.contains("internal error") {
        return "Sign-up failed. Common fixes: 1) In Firebase Console, go to Authentication → Sign-in method and enable 'Email/Password'. 2) Ensure you have internet. 3) Use a valid email and a password of 6+ characters."
    }
    return nsError.localizedDescription
}

private func storageErrorMessage(for error: Error) -> String {
    let ns = error as NSError
    guard ns.domain == StorageErrorDomain,
          let code = StorageErrorCode(rawValue: ns.code) else {
        return ns.localizedDescription
    }
    switch code {
    case .unauthorized:
        return "Photo upload was blocked. In Firebase Console → Storage → Rules, allow signed-in users to write files under profilePictures/ (e.g. match profilePictures/{fileName} where fileName == request.auth.uid + \".jpg\")."
    case .objectNotFound:
        return "The file wasn’t available on the server yet. Check your connection and try again."
    case .quotaExceeded:
        return "Storage quota exceeded. Try again later or contact support."
    default:
        return ns.localizedDescription
    }
}

@MainActor
class AuthService: ObservableObject {
    /// Lowercase letters/digits, optional single hyphens between segments (3–24 chars).
    private static let usernamePattern = try? NSRegularExpression(pattern: #"^[a-z0-9]+(-[a-z0-9]+)*$"#)

    @Published var currentUser: User?
    /// Set when someone signs back in during their 30-day deletion window (deletion is cancelled).
    @Published var accountRestoredNotice = false
    @Published var isAuthenticated = false
    @Published var isLoading = false
    /// True while cold-launch session restore / profile fetch is in flight.
    @Published var isResolvingSession = true
    @Published var errorMessage: String?
    
    private let auth = Auth.auth()
    private let db = Firestore.firestore()
    
    init() {
        checkAuthState()
    }
    
    func checkAuthState() {
        if let firebaseUser = auth.currentUser {
            isResolvingSession = true
            Task {
                await loadUserData(userId: firebaseUser.uid)
                isResolvingSession = false
            }
        } else {
            isResolvingSession = false
        }
    }

    /// Call on app launch / foreground: missing user docs or deleted Auth accounts force re-login.
    func validateSessionOrForceRelogin() async {
        isResolvingSession = true
        defer { isResolvingSession = false }
        guard let firebaseUser = auth.currentUser else {
            isAuthenticated = false
            currentUser = nil
            return
        }
        do {
            try await firebaseUser.reload()
        } catch {
            errorMessage = "Please login again"
            try? signOut()
            return
        }
        await loadUserData(userId: firebaseUser.uid)
    }

    /// Normalizes and validates slug username (lowercase letters, digits, hyphens; 3–24 chars).
    static func normalizeUsername(_ raw: String) -> String? {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t.hasPrefix("@") {
            t = String(t.dropFirst())
        }
        guard t.count >= 3, t.count <= 24 else { return nil }
        guard let regex = Self.usernamePattern,
              regex.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil else {
            return nil
        }
        return t
    }

    /// Reserves a unique username in Firestore, preferring `FirstLast` from the display name (no dashes).
    func reserveAvailableUsername(
        forUserId uid: String,
        email: String,
        preferredName: String? = nil
    ) async throws -> String {
        let base = UsernameGenerator.preferredBase(fromDisplayName: preferredName ?? "")
        for candidate in UsernameGenerator.uniqueCandidates(base: base) {
            guard let normalized = Self.normalizeUsername(candidate) else { continue }
            let usernameRef = db.collection("usernames").document(normalized)
            if (try? await usernameRef.getDocument())?.exists == true { continue }
            try await usernameRef.setData([
                "uid": uid,
                "email": email,
            ] as [String: Any])
            return normalized
        }
        throw AuthError.usernameGenerationFailed
    }

    /// Resolves a login identifier to the Firebase Auth email (real email or username mapped in Firestore).
    func resolveLoginToEmail(_ login: String) async throws -> String {
        let trimmed = login.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AuthError.invalidCredentials }
        if trimmed.contains("@") {
            return trimmed
        }
        guard let norm = Self.normalizeUsername(trimmed) else { throw AuthError.invalidCredentials }
        let snap = try await db.collection("usernames").document(norm).getDocument()
        guard let data = snap.data(), let email = data["email"] as? String, !email.isEmpty else {
            throw AuthError.invalidCredentials
        }
        return email
    }
    
    func signUp(
        email: String,
        password: String,
        name: String,
        dateOfBirth: Date? = nil
    ) async throws {
        isLoading = true
        errorMessage = nil
        
        defer { isLoading = false }
        
        do {
            // Create Firebase Auth user
            let result = try await auth.createUser(withEmail: email, password: password)
            let uid = result.user.uid

            let normalizedUsername = try await reserveAvailableUsername(
                forUserId: uid,
                email: email,
                preferredName: name
            )

            // Send email verification
            try await result.user.sendEmailVerification()
            
            // Create user document in Firestore
            var userData: [String: Any] = [
                "id": uid,
                "email": email,
                "username": normalizedUsername,
                "name": name,
                "skills": [],
                "isEmailVerified": false,
                "createdAt": Timestamp(),
                "lastSeen": Timestamp(),
                "blockedUsers": [],
                "newsletterOptIn": false,
                "notificationSettings": [
                    "pushEnabled": true,
                    "soundEnabled": true,
                    "circleNotificationsEnabled": true,
                    "privateMessageNotificationsEnabled": true
                ],
                "chatSettings": [
                    "readReceiptsEnabled": true,
                    "typingIndicatorsEnabled": true,
                    "lastSeenEnabled": true
                ],
                "hasCompletedOnboarding": false
            ]
            if let dob = dateOfBirth {
                userData["dateOfBirth"] = Timestamp(date: dob)
            }

            do {
                try await db.collection("users").document(uid).setData(userData)
            } catch {
                try? await db.collection("usernames").document(normalizedUsername).delete()
                try? await result.user.delete()
                throw error
            }
            
            // Load user data
            await loadUserData(userId: uid)
        } catch let err as AuthError {
            errorMessage = err.errorDescription
            throw err
        } catch {
            #if DEBUG
            print("[AuthService] SignUp error: \(error). NSError: \((error as NSError).description). Code: \((error as NSError).code), Domain: \((error as NSError).domain)")
            #endif
            errorMessage = authErrorMessage(for: error)
            throw error
        }
    }
    
    func signIn(login: String, password: String) async throws {
        isLoading = true
        errorMessage = nil
        
        defer { isLoading = false }
        
        do {
            let email = try await resolveLoginToEmail(login)
            try await signInWithEmail(email: email, password: password)
        } catch let err as AuthError {
            errorMessage = err.errorDescription
            throw err
        } catch {
            #if DEBUG
            print("[AuthService] SignIn error: \(error). NSError: \((error as NSError).description). Code: \((error as NSError).code), Domain: \((error as NSError).domain)")
            #endif
            errorMessage = authErrorMessage(for: error)
            throw error
        }
    }

    private func signInWithEmail(email: String, password: String) async throws {
        let result = try await auth.signIn(withEmail: email, password: password)

        try await result.user.reload()
        if !result.user.isEmailVerified {
            // Admin-seeded demo accounts (App Review) may set isEmailVerified in Firestore before Auth is verified.
            let userDoc = try await db.collection("users").document(result.user.uid).getDocument()
            let firestoreVerified = userDoc.data()?["isEmailVerified"] as? Bool ?? false
            if !firestoreVerified {
                throw AuthError.emailNotVerified
            }
        }

        await loadUserData(userId: result.user.uid)
        isAuthenticated = true
        try? await db.collection("users").document(result.user.uid).updateData(["isEmailVerified": true])
    }
    
    func signOut() throws {
        try auth.signOut()
        currentUser = nil
        isAuthenticated = false
    }
    
    func resendVerificationEmail() async throws {
        guard let user = auth.currentUser else {
            throw AuthError.noUser
        }
        
        try await user.sendEmailVerification()
    }
    
    func checkEmailVerification() async throws -> Bool {
        guard let user = auth.currentUser else {
            throw AuthError.noUser
        }
        
        try await user.reload()
        return user.isEmailVerified
    }
    
    func loadUserData(userId: String) async {
        do {
            let profileDoc = try await db.collection("users").document(userId).getDocument()
            // Account wiped / missing profile — force a fresh login.
            if !profileDoc.exists {
                errorMessage = "Please login again"
                try? signOut()
                return
            }
            // Signed back in within the 30-day window: cancel the scheduled deletion.
            if profileDoc.data()?["deletionRequestedAt"] != nil {
                await cancelAccountDeletion(userId: userId)
                accountRestoredNotice = true
            }
            if let email = auth.currentUser?.email {
                try? await ensureUsernameAssigned(userId: userId, email: email)
            }
            currentUser = try await fetchUserProfile(userId: userId)
            isAuthenticated = currentUser?.isEmailVerified ?? false
        } catch AuthError.userNotFound {
            errorMessage = "Please login again"
            try? signOut()
        } catch {
            // Deleted Auth user / invalid session.
            let ns = error as NSError
            if ns.domain == AuthErrorDomain || (error as? AuthError) != nil {
                errorMessage = "Please login again"
                try? signOut()
            } else {
                errorMessage = "Failed to load user data: \(error.localizedDescription)"
            }
        }
    }

    func updateUsername(_ rawUsername: String) async throws {
        guard let userId = auth.currentUser?.uid else { throw AuthError.noUser }
        guard let normalized = Self.normalizeUsername(rawUsername) else {
            let err = AuthError.invalidUsername
            errorMessage = err.errorDescription
            throw err
        }

        let current = currentUser?.username?.lowercased()
        if current == normalized {
            return
        }

        let usernameRef = db.collection("usernames").document(normalized)
        if (try? await usernameRef.getDocument())?.exists == true {
            let err = AuthError.usernameTaken
            errorMessage = err.errorDescription
            throw err
        }

        let email = currentUser?.email ?? auth.currentUser?.email ?? ""
        try await usernameRef.setData([
            "uid": userId,
            "email": email,
        ] as [String: Any])

        if let current, !current.isEmpty, current != normalized {
            try? await db.collection("usernames").document(current).delete()
        }

        try await db.collection("users").document(userId).updateData([
            "username": normalized,
            "lastSeen": Timestamp(),
        ] as [String: Any])

        await loadUserData(userId: userId)
        errorMessage = nil
    }

    /// Ensures OAuth and legacy accounts have a username assigned (from display name when possible).
    func ensureUsernameAssigned(userId: String, email: String) async throws {
        let ref = db.collection("users").document(userId)
        let snap = try await ref.getDocument()
        guard let data = snap.data() else { return }
        if let existing = data["username"] as? String,
           Self.normalizeUsername(existing) != nil {
            return
        }
        let preferredName = (data["name"] as? String)
            ?? auth.currentUser?.displayName
        let normalized = try await reserveAvailableUsername(
            forUserId: userId,
            email: email,
            preferredName: preferredName
        )
        try await ref.updateData([
            "username": normalized,
            "lastSeen": Timestamp(),
        ] as [String: Any])
    }

    func fetchUserProfile(userId: String) async throws -> User {
        let document = try await db.collection("users").document(userId).getDocument()
        guard let data = document.data() else {
            throw AuthError.userNotFound
        }

        return User(
            id: data["id"] as? String ?? userId,
            email: data["email"] as? String ?? "",
            name: data["name"] as? String ?? "",
            username: data["username"] as? String,
            profilePictureURL: data["profilePictureURL"] as? String,
            location: data["location"] as? String,
            bio: data["bio"] as? String,
            skills: data["skills"] as? [String] ?? [],
            latitude: data["latitude"] as? Double,
            longitude: data["longitude"] as? Double,
            isEmailVerified: data["isEmailVerified"] as? Bool ?? false,
            createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
            lastSeen: (data["lastSeen"] as? Timestamp)?.dateValue() ?? Date(),
            blockedUsers: data["blockedUsers"] as? [String] ?? [],
            // Missing field = account predates onboarding gate; skip for returning users.
            hasCompletedOnboarding: data["hasCompletedOnboarding"] as? Bool ?? true
        )
    }

    func markOnboardingCompletedInFirestore() async throws {
        guard let userId = auth.currentUser?.uid else { return }
        try await db.collection("users").document(userId).updateData([
            "hasCompletedOnboarding": true,
        ])
        if let user = currentUser {
            currentUser = User(
                id: user.id,
                email: user.email,
                name: user.name,
                username: user.username,
                profilePictureURL: user.profilePictureURL,
                location: user.location,
                bio: user.bio,
                skills: user.skills,
                latitude: user.latitude,
                longitude: user.longitude,
                isEmailVerified: user.isEmailVerified,
                createdAt: user.createdAt,
                lastSeen: user.lastSeen,
                blockedUsers: user.blockedUsers,
                followingUserIds: user.followingUserIds,
                joinedCircleIds: user.joinedCircleIds,
                hasCompletedOnboarding: true,
                notificationSettings: user.notificationSettings,
                chatSettings: user.chatSettings
            )
        }
    }
    
    func updateUserProfile(
        name: String? = nil,
        location: String? = nil,
        bio: String? = nil,
        skills: [String]? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil
    ) async throws {
        guard let userId = auth.currentUser?.uid else {
            throw AuthError.noUser
        }
        
        var updateData: [String: Any] = [
            "lastSeen": Timestamp(),
        ]
        
        if let name {
            updateData["name"] = name
        }
        if let location {
            updateData["location"] = location
        }
        if let bio {
            updateData["bio"] = bio
        }
        if let skills {
            updateData["skills"] = skills
        }
        if let latitude {
            updateData["latitude"] = latitude
        }
        if let longitude {
            updateData["longitude"] = longitude
        }
        
        try await db.collection("users").document(userId).updateData(updateData)
        await loadUserData(userId: userId)
    }

    /// Resizes if needed, uploads JPEG to Storage, updates `profilePictureURL` on the user doc, then reloads local user.
    func uploadProfilePhoto(imageData: Data) async throws {
        errorMessage = nil
        guard let userId = auth.currentUser?.uid else { throw AuthError.noUser }

        let jpegData: Data
        do {
            jpegData = try Self.prepareProfileImageJPEGData(imageData)
        } catch let err as AuthError {
            errorMessage = err.errorDescription
            throw err
        }

        let storage = FirebaseAppStorage.storage
        let ref = storage.reference().child("profilePictures/\(userId).jpg")
        let meta = StorageMetadata()
        meta.contentType = "image/jpeg"

        do {
            _ = try await ref.putDataAsync(jpegData, metadata: meta)
            let url = try await Self.downloadURLAfterUpload(ref)
            try await db.collection("users").document(userId).updateData([
                "profilePictureURL": url.absoluteString,
                "lastSeen": Timestamp(),
            ] as [String: Any])
            await loadUserData(userId: userId)
        } catch {
            errorMessage = storageErrorMessage(for: error)
            throw error
        }
    }

    /// After `putDataAsync`, `downloadURL()` can briefly return object-not-found; retry a few times.
    private static func downloadURLAfterUpload(_ ref: StorageReference) async throws -> URL {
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

    /// Produces JPEG bytes (correct `contentType`) or throws — avoids uploading non-image data as `.jpg`.
    private static func prepareProfileImageJPEGData(_ data: Data) throws -> Data {
        guard !data.isEmpty else { throw AuthError.invalidProfileImage }
        guard let image = UIImage(data: data) else { throw AuthError.invalidProfileImage }

        let maxDim: CGFloat = 1024
        let size = image.size
        let longest = max(size.width, size.height)

        guard longest > maxDim, longest > 0 else {
            guard let jpeg = image.jpegData(compressionQuality: 0.88) else { throw AuthError.invalidProfileImage }
            return jpeg
        }

        let scale = maxDim / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        guard let jpeg = resized.jpegData(compressionQuality: 0.88) else { throw AuthError.invalidProfileImage }
        return jpeg
    }

    // MARK: - Password reset

    func sendPasswordReset(email: String) async throws {
        try await auth.sendPasswordReset(withEmail: email)
    }

    /// Resolves username (or email) then sends Firebase’s reset email to the account’s email.
    func sendPasswordReset(login: String) async throws {
        let email = try await resolveLoginToEmail(login)
        try await auth.sendPasswordReset(withEmail: email)
    }

    // MARK: - Sign in with Apple (Firebase)

    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let credential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: rawNonce, fullName: fullName)
            let result = try await auth.signIn(with: credential)
            let fallback = Self.displayName(from: fullName, firebaseUser: result.user)
            try await ensureOAuthUserDocument(firebaseUser: result.user, fallbackName: fallback)
            await loadUserData(userId: result.user.uid)
            isAuthenticated = true
        } catch {
            errorMessage = authErrorMessage(for: error)
            throw error
        }
    }

    // MARK: - Sign in with Google (Firebase)

    func signInWithGoogle(presenting viewController: UIViewController) async throws {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        guard let clientID = FirebaseApp.app()?.options.clientID else {
            let err = NSError(
                domain: "AuthService",
                code: -10,
                userInfo: [NSLocalizedDescriptionKey: "Missing CLIENT_ID in GoogleService-Info.plist."]
            )
            errorMessage = err.localizedDescription
            throw err
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)

        do {
            let signInResult = try await GIDSignIn.sharedInstance.signIn(withPresenting: viewController)
            guard let idToken = signInResult.user.idToken?.tokenString else {
                throw NSError(
                    domain: "AuthService",
                    code: -11,
                    userInfo: [NSLocalizedDescriptionKey: "Google did not return an ID token."]
                )
            }
            let accessToken = signInResult.user.accessToken.tokenString
            let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: accessToken)
            let result = try await auth.signIn(with: credential)
            let name = result.user.displayName ?? signInResult.user.profile?.name
            try await ensureOAuthUserDocument(firebaseUser: result.user, fallbackName: name)
            await loadUserData(userId: result.user.uid)
            isAuthenticated = true
        } catch {
            errorMessage = authErrorMessage(for: error)
            throw error
        }
    }

    private static func displayName(from components: PersonNameComponents?, firebaseUser: FirebaseAuth.User) -> String? {
        let fn = components?.givenName ?? ""
        let ln = components?.familyName ?? ""
        if !fn.isEmpty || !ln.isEmpty {
            return [fn, ln].filter { !$0.isEmpty }.joined(separator: " ")
        }
        if let dn = firebaseUser.displayName, !dn.isEmpty { return dn }
        if let email = firebaseUser.email, let first = email.split(separator: "@").first { return String(first) }
        return nil
    }

    private func ensureOAuthUserDocument(firebaseUser: FirebaseAuth.User, fallbackName: String?) async throws {
        let uid = firebaseUser.uid
        let ref = db.collection("users").document(uid)
        let snap = try await ref.getDocument()
        let email = firebaseUser.email ?? ""
        let name = firebaseUser.displayName ?? fallbackName ?? (email.split(separator: "@").first.map(String.init) ?? "User")

        if !snap.exists {
            let username = try await reserveAvailableUsername(
                forUserId: uid,
                email: email,
                preferredName: name
            )
            let userData: [String: Any] = [
                "id": uid,
                "email": email,
                "username": username,
                "name": name,
                "skills": [],
                "isEmailVerified": true,
                "createdAt": Timestamp(),
                "lastSeen": Timestamp(),
                "blockedUsers": [],
                "notificationSettings": [
                    "pushEnabled": true,
                    "soundEnabled": true,
                    "circleNotificationsEnabled": true,
                    "privateMessageNotificationsEnabled": true,
                ],
                "chatSettings": [
                    "readReceiptsEnabled": true,
                    "typingIndicatorsEnabled": true,
                    "lastSeenEnabled": true,
                ],
                "hasCompletedOnboarding": false,
            ]
            try await ref.setData(userData)
        } else {
            try await ensureUsernameAssigned(userId: uid, email: email)
            try await ref.updateData([
                "isEmailVerified": true,
                "lastSeen": Timestamp(),
            ] as [String: Any])
        }
    }

    /// `true` if the signed-in Firebase user has the email/password provider linked.
    func isEmailPasswordUser() -> Bool {
        guard let user = auth.currentUser else { return false }
        return user.providerData.contains { $0.providerID == EmailAuthProviderID }
    }

    func updatePassword(currentPassword: String, newPassword: String) async throws {
        errorMessage = nil
        guard let user = auth.currentUser, let email = user.email else {
            throw AuthError.noUser
        }
        guard isEmailPasswordUser() else {
            let msg = "Password changes are only available for accounts that use email and password."
            errorMessage = msg
            throw NSError(domain: "AuthService", code: -30, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        guard newPassword.count >= 6 else {
            let msg = "Use at least 6 characters for your new password."
            errorMessage = msg
            throw NSError(domain: "AuthService", code: -31, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        let credential = EmailAuthProvider.credential(withEmail: email, password: currentPassword)
        do {
            try await user.reauthenticate(with: credential)
            try await user.updatePassword(to: newPassword)
            errorMessage = nil
        } catch {
            errorMessage = authErrorMessage(for: error)
            throw error
        }
    }

    /// Permanently deletes Firestore profile data and the Firebase Auth account.
    // MARK: - Account deletion (30-day grace period)

    static let deletionGraceDays = 30

    /// Hides the account and its posts now; the admin portal permanently deletes everything
    /// after 30 days. Signing back in before then cancels it (see loadUserData).
    func requestAccountDeletion() async throws {
        errorMessage = nil
        guard let uid = auth.currentUser?.uid else { throw AuthError.noUser }
        let deleteOn = Calendar.current.date(byAdding: .day, value: Self.deletionGraceDays, to: Date()) ?? Date()
        do {
            try await db.collection("users").document(uid).setData([
                "deletionRequestedAt": FieldValue.serverTimestamp(),
                "deletionScheduledFor": Timestamp(date: deleteOn),
            ], merge: true)
            try await setContentHidden(userId: uid, hidden: true)
        } catch {
            errorMessage = authErrorMessage(for: error)
            throw error
        }
        try signOut()
    }

    func cancelAccountDeletion(userId: String) async {
        try? await db.collection("users").document(userId).updateData([
            "deletionRequestedAt": FieldValue.delete(),
            "deletionScheduledFor": FieldValue.delete(),
        ])
        try? await setContentHidden(userId: userId, hidden: false)
    }

    /// Hides (or brings back) the person's posts and help cards. Only touches items hidden for deletion,
    /// so posts a moderator hid stay hidden.
    private func setContentHidden(userId: String, hidden: Bool) async throws {
        for collection in ["posts", "helpCards"] {
            let snap = try await db.collection(collection).whereField("authorId", isEqualTo: userId).getDocuments()
            for doc in snap.documents {
                let d = doc.data()
                if hidden {
                    guard (d["isHidden"] as? Bool) != true else { continue }
                    try await doc.reference.updateData(["isHidden": true, "hiddenReason": "account_deletion"])
                } else if (d["hiddenReason"] as? String) == "account_deletion" {
                    try await doc.reference.updateData(["isHidden": false, "hiddenReason": FieldValue.delete()])
                }
            }
        }
    }

    func deleteAccount(password: String? = nil) async throws {
        errorMessage = nil
        guard let user = auth.currentUser else { throw AuthError.noUser }

        let uid = user.uid
        let usernameKey = currentUser?.username?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if let usernameKey, !usernameKey.isEmpty {
            try? await db.collection("usernames").document(usernameKey).delete()
        }

        do {
            try await db.collection("users").document(uid).delete()
        } catch {
            errorMessage = authErrorMessage(for: error)
            throw error
        }

        do {
            try await user.delete()
        } catch {
            let ns = error as NSError
            if ns.code == AuthErrorCode.requiresRecentLogin.rawValue {
                let msg = "For security, sign in again, then delete your account."
                errorMessage = msg
                throw NSError(domain: "AuthService", code: ns.code, userInfo: [NSLocalizedDescriptionKey: msg])
            }
            errorMessage = authErrorMessage(for: error)
            throw error
        }

        currentUser = nil
        isAuthenticated = false
    }
}

enum AuthError: LocalizedError {
    case emailNotVerified
    case noUser
    case invalidCredentials
    case invalidUsername
    case usernameTaken
    case usernameGenerationFailed
    case invalidProfileImage
    case userNotFound

    var errorDescription: String? {
        switch self {
        case .emailNotVerified:
            return "Please verify your email address before signing in."
        case .noUser:
            return "No user is currently signed in."
        case .invalidCredentials:
            return "Invalid username or password."
        case .invalidUsername:
            return "Usernames must be 3–24 characters using lowercase letters and numbers (e.g. fatima or noumanabidi)."
        case .usernameTaken:
            return "That username is already taken."
        case .usernameGenerationFailed:
            return "Could not create a username. Please try again."
        case .invalidProfileImage:
            return "Couldn’t read that photo. Try choosing a different image."
        case .userNotFound:
            return "Please login again"
        }
    }
}
