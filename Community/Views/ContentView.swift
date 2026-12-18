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
    @EnvironmentObject var supportService: SupportService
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
                supportService.startWatchingThread()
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
                supportService.startWatchingThread()
                Task {
                    await savedPostsService.loadSavedPosts()
                    await moderationService.load()
                }
            } else {
                notificationService.stopListening()
                supportService.stopAll()
                savedPostsService.clearLocalState()
                moderationService.clearLocalState()
            }
        }
        .alert("Welcome back", isPresented: Binding(
            get: { authViewModel.authService.accountRestoredNotice },
            set: { if !$0 { authViewModel.authService.accountRestoredNotice = false } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your account deletion was cancelled, and your posts are visible again.")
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
