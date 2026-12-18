//
//  HelpDeskCommunityApp.swift
//  Helpdecks
//

import SwiftUI
import SwiftData

@main
struct CommunityApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var authViewModel = AuthViewModel()
    @StateObject private var locationService = LocationService()
    @StateObject private var joinedCirclesStore = JoinedCirclesStore()
    @StateObject private var feedViewModel = FeedViewModel()
    @StateObject private var followService = FollowService()
    @StateObject private var savedPostsService = SavedPostsService()
    @StateObject private var messageRequestService = MessageRequestService()
    @StateObject private var moderationService = ModerationService()
    @StateObject private var notificationService = NotificationService()
    @StateObject private var deepLinkRouter = DeepLinkRouter()
    @StateObject private var supportService = SupportService()

    init() {
        // Dark ivy everywhere UIKit draws its own backgrounds (List, Form, nav bars).
        UICollectionView.appearance().backgroundColor = Theme.uiBackground
        UITableView.appearance().backgroundColor = Theme.uiBackground
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = Theme.uiBackground
        nav.shadowColor = .clear
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .background(Theme.background.ignoresSafeArea())
                .environmentObject(authViewModel)
                .environmentObject(locationService)
                .environmentObject(joinedCirclesStore)
                .environmentObject(feedViewModel)
                .environmentObject(followService)
                .environmentObject(savedPostsService)
                .environmentObject(messageRequestService)
                .environmentObject(moderationService)
                .environmentObject(notificationService)
                .environmentObject(deepLinkRouter)
                .environmentObject(supportService)
                // Shared post links (Universal Links and helpdesk://post/<id>).
                .onOpenURL { url in deepLinkRouter.handle(url) }
                .modelContainer(for: [User.self, Circle.self, Message.self, Post.self, Comment.self, HelpCard.self])
                .task {
                    await followService.loadFollowing()
                    await savedPostsService.loadSavedPosts()
                    await moderationService.load()
                    await joinedCirclesStore.loadFromFirestore()
                }
        }
    }
}
