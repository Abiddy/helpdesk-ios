//
//  AuthViewModel.swift
//  HelpDeskCommunity
//
//  Created on Feb 12, 2026.
//

import Foundation
import SwiftUI
import FirebaseAuth

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isSignedIn = false
    @Published var showTermsAcceptance = false
    @Published var showEmailVerification = false
    @Published var emailToVerify: String?
    /// Per Firebase uid; `true` until we know user needs onboarding (see `refreshOnboardingFromDefaults()`).
    @Published var hasCompletedOnboarding = true
    /// Shown from Profile (change password / delete account).
    @Published var profileActionError: String?

    let authService = AuthService()
    private let userDefaults = UserDefaults.standard
    private let termsAcceptedKey = Constants.UserDefaultsKeys.termsAccepted
    private let ndaAcceptedLegacyKey = Constants.UserDefaultsKeys.ndaAcceptedLegacy
    private let onboardingDonePrefix = "helpdesk_onboarding_done_"

    init() {
        checkTermsAcceptanceStatus()
        checkAuthStatus()
        refreshOnboardingFromDefaults()
    }
    
    // MARK: - Terms acceptance (first launch)

    func checkTermsAcceptanceStatus() {
        if userDefaults.bool(forKey: termsAcceptedKey) {
            showTermsAcceptance = false
            return
        }
        showTermsAcceptance = true
    }

    func acceptTermsAndPrivacy() {
        userDefaults.set(true, forKey: termsAcceptedKey)
        userDefaults.set(true, forKey: ndaAcceptedLegacyKey)
        showTermsAcceptance = false
    }
    
    // MARK: - Authentication
    func signUp(
        email: String,
        password: String,
        name: String,
        dateOfBirth: Date? = nil
    ) async {
        do {
            try await authService.signUp(
                email: email,
                password: password,
                name: name,
                dateOfBirth: dateOfBirth
            )
            emailToVerify = email
            showEmailVerification = true
        } catch {
            print("Sign up error: \(error.localizedDescription)")
        }
    }
    
    func signIn(login: String, password: String) async {
        do {
            try await authService.signIn(login: login, password: password)
            isSignedIn = authService.isAuthenticated
            refreshOnboardingFromDefaults()
        } catch {
            print("Sign in error: \(error.localizedDescription)")
        }
    }

    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async {
        do {
            try await authService.signInWithApple(idToken: idToken, rawNonce: rawNonce, fullName: fullName)
            isSignedIn = authService.isAuthenticated
            refreshOnboardingFromDefaults()
        } catch {
            print("Apple sign-in error: \(error.localizedDescription)")
        }
    }

    func signInWithGoogle() async {
        guard let root = EcoAuthPresenter.rootViewController() else { return }
        do {
            try await authService.signInWithGoogle(presenting: root)
            isSignedIn = authService.isAuthenticated
            refreshOnboardingFromDefaults()
        } catch {
            print("Google sign-in error: \(error.localizedDescription)")
        }
    }

    func sendPasswordReset(email: String) async -> String? {
        do {
            try await authService.sendPasswordReset(email: email)
            return nil
        } catch {
            return authService.errorMessage ?? error.localizedDescription
        }
    }

    /// Accepts username or email; resolves to the account email for Firebase’s reset link.
    func sendPasswordReset(login: String) async -> String? {
        do {
            try await authService.sendPasswordReset(login: login)
            return nil
        } catch {
            return authService.errorMessage ?? error.localizedDescription
        }
    }

    /// Keep session flag in sync when `AuthService` finishes restoring Firebase (e.g. cold launch).
    func syncFromAuthService() {
        isSignedIn = authService.isAuthenticated
        refreshOnboardingFromDefaults()
    }

    func refreshOnboardingFromDefaults() {
        guard let uid = Auth.auth().currentUser?.uid, isSignedIn else {
            hasCompletedOnboarding = true
            return
        }

        let localDone = userDefaults.bool(forKey: onboardingDonePrefix + uid)
        let remoteDone = authService.currentUser?.hasCompletedOnboarding == true

        if localDone || remoteDone {
            hasCompletedOnboarding = true
            if !localDone {
                userDefaults.set(true, forKey: onboardingDonePrefix + uid)
            }
            if !remoteDone {
                Task { try? await authService.markOnboardingCompletedInFirestore() }
            }
            return
        }

        hasCompletedOnboarding = false
    }

    func markOnboardingCompleted() {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        userDefaults.set(true, forKey: onboardingDonePrefix + uid)
        hasCompletedOnboarding = true
        Task { try? await authService.markOnboardingCompletedInFirestore() }
    }
    
    func signOut() {
        do {
            try authService.signOut()
            isSignedIn = false
            hasCompletedOnboarding = true
        } catch {
            print("Sign out error: \(error.localizedDescription)")
        }
    }

    var isEmailPasswordSignIn: Bool {
        authService.isEmailPasswordUser()
    }

    func updatePassword(currentPassword: String, newPassword: String) async {
        profileActionError = nil
        do {
            try await authService.updatePassword(currentPassword: currentPassword, newPassword: newPassword)
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    /// Schedules deletion in 30 days and signs out (Settings → Delete account).
    func requestAccountDeletion() async {
        profileActionError = nil
        do {
            try await authService.requestAccountDeletion()
            isSignedIn = false
            hasCompletedOnboarding = true
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func deleteAccount(password: String?) async {
        profileActionError = nil
        do {
            try await authService.deleteAccount(password: password)
            isSignedIn = false
            hasCompletedOnboarding = true
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func uploadProfilePhoto(data: Data) async {
        profileActionError = nil
        do {
            try await authService.uploadProfilePhoto(imageData: data)
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func saveDisplayName(_ name: String) async {
        profileActionError = nil
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            profileActionError = "Name can’t be empty."
            return
        }
        do {
            try await authService.updateUserProfile(name: trimmed)
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func saveProfileDetails(name: String, location: String, bio: String, skills: [String]? = nil) async {
        profileActionError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            profileActionError = "Name can’t be empty."
            return
        }
        do {
            try await authService.updateUserProfile(
                name: trimmedName,
                location: location.trimmingCharacters(in: .whitespacesAndNewlines),
                bio: bio.trimmingCharacters(in: .whitespacesAndNewlines),
                skills: skills
            )
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func saveSkills(_ skills: [String]) async {
        profileActionError = nil
        do {
            try await authService.updateUserProfile(skills: skills)
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func saveUsername(_ rawUsername: String) async {
        profileActionError = nil
        do {
            try await authService.updateUsername(rawUsername)
        } catch {
            profileActionError = authService.errorMessage ?? error.localizedDescription
        }
    }

    func suggestUsername() -> String {
        UsernameGenerator.generate()
    }

    func resendVerificationEmail() async {
        do {
            try await authService.resendVerificationEmail()
        } catch {
            print("Resend verification error: \(error.localizedDescription)")
        }
    }
    
    func checkEmailVerification() async {
        do {
            let isVerified = try await authService.checkEmailVerification()
            if isVerified {
                await authService.loadUserData(userId: authService.currentUser?.id ?? "")
                isSignedIn = true
                showEmailVerification = false
                refreshOnboardingFromDefaults()
            }
        } catch {
            print("Check verification error: \(error.localizedDescription)")
        }
    }
    
    private func checkAuthStatus() {
        syncFromAuthService()
    }
}
