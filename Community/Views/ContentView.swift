//
//  ContentView.swift
//  Helpdecks
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @EnvironmentObject var locationService: LocationService
    @EnvironmentObject var messageRequestService: MessageRequestService
    @EnvironmentObject var savedPostsService: SavedPostsService
    @EnvironmentObject var moderationService: ModerationService
    @EnvironmentObject var notificationService: NotificationService
    @State private var isResolvingSession = true

    var body: some View {
        ZStack {
            if isResolvingSession {
                LaunchLoadingView()
            } else if authViewModel.showTermsAcceptance {
                TermsAcceptanceView()
            } else if authViewModel.showEmailVerification {
                EmailVerificationView()
            } else if authViewModel.isSignedIn {
                if authViewModel.hasCompletedOnboarding {
                    MainTabView()
                } else {
                    OnboardingFlowView()
                }
            } else {
                AuthenticationView()
            }
        }
        .alert(
            "Please login again",
            isPresented: Binding(
                get: {
                    (authViewModel.authService.errorMessage ?? "")
                        .localizedCaseInsensitiveContains("please login again")
                },
                set: { if !$0 { authViewModel.authService.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                authViewModel.authService.errorMessage = nil
                authViewModel.syncFromAuthService()
            }
        } message: {
            Text("Your session is no longer valid. Sign in to continue.")
        }
        .onAppear {
            isResolvingSession = authViewModel.authService.isResolvingSession
            locationService.requestLocationPermission()
            authViewModel.syncFromAuthService()
            syncMessageOfferBadgeListener()
            if authViewModel.isSignedIn {
                notificationService.startListening()
            }
            Task { await authViewModel.authService.validateSessionOrForceRelogin() }
        }
        .onReceive(authViewModel.authService.$isAuthenticated) { _ in
            authViewModel.syncFromAuthService()
        }
        .onReceive(authViewModel.authService.$currentUser) { _ in
            authViewModel.refreshOnboardingFromDefaults()
        }
        .onReceive(authViewModel.authService.$isResolvingSession) { resolving in
            isResolvingSession = resolving
        }
        .onChange(of: authViewModel.isSignedIn) { _, signedIn in
            syncMessageOfferBadgeListener()
            if signedIn {
                notificationService.startListening()
                Task {
                    await savedPostsService.loadSavedPosts()
                    await moderationService.load()
                }
            } else {
                notificationService.stopListening()
                savedPostsService.clearLocalState()
                moderationService.clearLocalState()
            }
        }
        .onChange(of: authViewModel.hasCompletedOnboarding) { _, _ in
            syncMessageOfferBadgeListener()
        }
    }

    /// Badge counts **incoming** pending offers for the signed-in post author (Firestore `recipientId`).
    private func syncMessageOfferBadgeListener() {
        if authViewModel.isSignedIn, authViewModel.hasCompletedOnboarding {
            messageRequestService.startListeningForPendingIncomingOffers()
        } else {
            messageRequestService.stopListeningForPendingIncomingOffers()
        }
    }
}
