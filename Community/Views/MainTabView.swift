//
//  MainTabView.swift
//  Helpdecks
//

import SwiftUI
import UIKit
import PhotosUI
import HelpDeskFonts

struct MainTabView: View {
    @EnvironmentObject private var deepLinkRouter: DeepLinkRouter
    @State private var selectedTab = 0
    @State private var showCreatePost = false
    @State private var showCreateHelpCard = false
    @State private var hideTabBarForCreatePost = false
    @State private var hideTabBarForHelpDeckCreate = false
    @State private var hideTabBarForChat = false
    @State private var hideTabBarForPostDetail = false
    @State private var tabBarCollapsed = false

    private var forceHideTabBar: Bool {
        hideTabBarForCreatePost
            || hideTabBarForHelpDeckCreate
            || hideTabBarForChat
            || hideTabBarForPostDetail
    }

    var body: some View {
        ZStack(alignment: .top) {
            mainContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(selectedTab)
                .transition(.opacity)

            if showCreatePost {
                CreatePostFullPageView(isPresented: $showCreatePost)
                    .environmentObject(feedViewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Theme.background)
                    .transition(.opacity)
                    .zIndex(100)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .animation(.easeOut(duration: 0.12), value: selectedTab)
        .animation(.easeInOut(duration: 0.28), value: showCreatePost)
        .environment(\.hideMainTabBar, $hideTabBarForPostDetail)
        // A shared post link was opened: show that post's Help card on top.
        .fullScreenCover(item: $deepLinkRouter.pendingPost) { link in
            NavigationStack {
                LinkedPostHelpCardView(postId: link.id)
            }
            .preferredColorScheme(.dark)
        }
        .onChange(of: showCreatePost) { _, isShowing in
            hideTabBarForCreatePost = isShowing
        }
        .onChange(of: showCreateHelpCard) { _, isShowing in
            hideTabBarForHelpDeckCreate = isShowing
        }
        .onChange(of: selectedTab) { _, _ in
            tabBarCollapsed = false
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !forceHideTabBar {
                Color.clear
                    .frame(height: tabBarCollapsed ? 0 : 52)
                    .animation(.spring(response: 0.34, dampingFraction: 0.88), value: tabBarCollapsed)
            }
        }
        .overlay(alignment: .bottom) {
            if !forceHideTabBar {
                ModularTabBar(
                    selectedTab: $selectedTab,
                    showCreatePost: $showCreatePost
                )
                .offset(y: tabBarCollapsed ? 110 : 0)
                .opacity(tabBarCollapsed ? 0 : 1)
                .allowsHitTesting(!tabBarCollapsed)
                .animation(.spring(response: 0.34, dampingFraction: 0.88), value: tabBarCollapsed)
                .padding(.bottom, -16) // sit low, just above the home indicator
            }
        }
    }

    @EnvironmentObject private var feedViewModel: FeedViewModel

    @ViewBuilder
    private var mainContent: some View {
        switch selectedTab {
        case 0:
            HomeView(
                selectedTab: $selectedTab,
                tabBarCollapsed: $tabBarCollapsed,
                showCreatePost: $showCreatePost
            )
        case 1:
            GroupsPanel(
                onDone: {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
                        selectedTab = 0
                    }
                },
                tabBarCollapsed: $tabBarCollapsed
            )
        case 2:
            HelpDeckSwipeView(
                hideMainTabBar: $hideTabBarForHelpDeckCreate,
                showCreateHelpCard: $showCreateHelpCard
            )
        case 3:
            ChatsView(
                hideMainTabBar: $hideTabBarForChat,
                selectedTab: $selectedTab,
                tabBarCollapsed: $tabBarCollapsed
            )
        case 4:
            ProfileView(tabBarCollapsed: $tabBarCollapsed)
        default:
            HomeView(
                selectedTab: $selectedTab,
                tabBarCollapsed: $tabBarCollapsed,
                showCreatePost: $showCreatePost
            )
        }
    }
}

// MARK: - Modular Tab Bar (extracted to fix compiler type-check)

struct ModularTabBar: View {
    @Binding var selectedTab: Int
    @Binding var showCreatePost: Bool
    @EnvironmentObject private var messageRequestService: MessageRequestService
    @Namespace private var tabSelectionNS

    /// Home · Circles · (+) · Help Deck · Messages (custom icons in Assets.xcassets/Nav*)
    private let leftTabs: [(systemIcon: String, selectedIcon: String, tag: Int)] = [
        ("NavHome", "NavHomeFill", 0),
        ("NavCircles", "NavCirclesFill", 1),
    ]

    private let rightTabs: [(systemIcon: String, selectedIcon: String, tag: Int)] = [
        ("NavDeck", "NavDeckFill", 2),
        ("NavMessages", "NavMessagesFill", 3),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(leftTabs, id: \.tag) { tab in
                tabButton(
                    systemIcon: tab.systemIcon,
                    selectedIcon: tab.selectedIcon,
                    tag: tab.tag
                )
            }

            createPostButton

            ForEach(rightTabs, id: \.tag) { tab in
                tabButton(
                    systemIcon: tab.systemIcon,
                    selectedIcon: tab.selectedIcon,
                    tag: tab.tag
                )
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
        .background { glossyBarBackground }
        .padding(.horizontal, 14)
    }

    /// Threads-like glass: lighter blur, more see-through (less milky white).
    private var glossyBarBackground: some View {
        Capsule(style: .continuous)
            .fill(.ultraThinMaterial)
            .background {
                Capsule(style: .continuous)
                    .fill(Theme.surface.opacity(0.82))
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.6)
            }
            .shadow(color: .black.opacity(0.35), radius: 14, x: 0, y: 4)
    }

    private var createPostButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.28)) {
                showCreatePost = true
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 27, weight: .medium))
                .foregroundStyle(Theme.textPrimary.opacity(0.9))
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel("Make a post")
    }

    private func tabButton(systemIcon: String, selectedIcon: String, tag: Int) -> some View {
        let selected = selectedTab == tag
        let offerBadgeCount = (tag == 3) ? messageRequestService.pendingIncomingRequestCount : 0

        return Button {
            withAnimation(.easeOut(duration: 0.12)) {
                selectedTab = tag
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(selected ? selectedIcon : systemIcon)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .foregroundStyle(selected ? Theme.textPrimary : Theme.textPrimary.opacity(0.55))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background {
                        if selected {
                            // Threads-style: the highlight fills almost the whole slot.
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.12))
                                .padding(.horizontal, 2)
                                .matchedGeometryEffect(id: "tabSelectionPill", in: tabSelectionNS)
                        }
                    }

                if offerBadgeCount > 0 {
                    Text(offerBadgeCount > 99 ? "99+" : "\(offerBadgeCount)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, offerBadgeCount > 9 ? 4 : 5)
                        .padding(.vertical, 1.5)
                        .background(Color.red)
                        .clipShape(Capsule())
                        .offset(x: -14, y: 8)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel(tabAccessibilityLabel(tag: tag, badgeCount: offerBadgeCount))
    }

    private func tabAccessibilityLabel(tag: Int, badgeCount: Int) -> String {
        let name: String
        switch tag {
        case 0: name = "Home"
        case 1: name = "Circles"
        case 2: name = "Cards"
        case 3: name = "Messages"
        default: name = "Tab"
        }
        if tag == 3, badgeCount > 0 {
            return "\(name), \(badgeCount) pending offer\(badgeCount == 1 ? "" : "s")"
        }
        return name
    }
}

/// Compact profile avatar for the home feed navigation bar (no ring/border/background).
private struct FeedNavProfileAvatar: View {
    @EnvironmentObject private var authViewModel: AuthViewModel

    var body: some View {
        Group {
            if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
               let url = URL(string: urlString),
               !urlString.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        feedNavAvatarPlaceholder
                    }
                }
            } else {
                feedNavAvatarPlaceholder
            }
        }
        .frame(width: 30, height: 30)
        .clipShape(SwiftUI.Circle())
        .contentShape(SwiftUI.Circle())
    }

    private var feedNavAvatarPlaceholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 15))
                .foregroundStyle(Color(.systemGray2))
        }
    }
}

// MARK: - Home Tab

struct HomeView: View {
    @Binding var selectedTab: Int
    @Binding var tabBarCollapsed: Bool
    @Binding var showCreatePost: Bool
    @EnvironmentObject var authViewModel: AuthViewModel
    @EnvironmentObject var joinedCirclesStore: JoinedCirclesStore
    @EnvironmentObject var feedViewModel: FeedViewModel
    @EnvironmentObject var followService: FollowService
    @EnvironmentObject var messageRequestService: MessageRequestService
    @EnvironmentObject var notificationService: NotificationService
    @EnvironmentObject var supportService: SupportService

    private var visiblePosts: [Post] { feedViewModel.posts }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    HomeWelcomeBanner(
                        onCreatePost: {
                            withAnimation(.easeInOut(duration: 0.28)) {
                                showCreatePost = true
                            }
                        },
                        onExploreGroups: {
                            selectedTab = 1
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                    if feedViewModel.isLoading && visiblePosts.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else if visiblePosts.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 40))
                                .foregroundColor(.secondary)
                            Text("No posts yet. Be the first to post!")
                                .font(.manrope(.subheadline))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(visiblePosts, id: \.id) { post in
                                PostCardView(
                                    post: post,
                                    onOfferHelp: { Task {
                                        do {
                                            try await messageRequestService.submitOfferToHelp(post: post)
                                        } catch {
                                            #if DEBUG
                                            print("[HomeView] submitOfferToHelp error: \(error)")
                                            #endif
                                        }
                                    } },
                                    onDeleted: {
                                        feedViewModel.removePostLocally(id: post.id)
                                    }
                                )
                            }
                        }
                        .padding(.bottom, 12)
                    }
                }
            }
            .hideTabBarOnScroll($tabBarCollapsed)
            .background(Theme.background)
            .refreshable { await loadFeed() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                homeTopBar
            }
            .task {
                // Load once. Returning from a Help card (or another tab) keeps the
                // existing list and scroll position; pull to refresh reloads.
                guard visiblePosts.isEmpty else { return }
                await loadFeed()
            }
        }
    }

    /// Brand center, notifications left, profile right.
    private var homeTopBar: some View {
        HStack {
            NavigationLink {
                NotificationsView(onOpenMessages: { selectedTab = 3 })
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell")
                        .font(.system(size: 20, weight: .medium))
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                    if notificationService.unreadCount > 0 {
                        Text(notificationService.unreadCount > 99 ? "99+" : "\(notificationService.unreadCount)")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, notificationService.unreadCount > 9 ? 4 : 5)
                            .padding(.vertical, 1.5)
                            .background(Color.red)
                            .clipShape(Capsule())
                            .offset(x: 4, y: -2)
                    }
                }
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel(
                notificationService.unreadCount > 0
                    ? "Notifications, \(notificationService.unreadCount) unread"
                    : "Notifications"
            )

            // HelpDesk Support: quick answers + chat with the team. Green dot = the team replied.
            NavigationLink {
                SupportChatView()
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "headphones")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                    if supportService.hasUnreadReply {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().stroke(Theme.background, lineWidth: 2))
                            .offset(x: -3, y: 5)
                    }
                }
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel(supportService.hasUnreadReply ? "HelpDesk Support, new reply" : "HelpDesk Support")

            Spacer(minLength: 0)

            HStack(spacing: 7) {
                Image("LandingLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
                Text("HelpDesk")
                    .font(.manrope(.title3, weight: .bold))
                    .foregroundStyle(Constants.UI.feedNavTitleGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 0)

            // Keeps the logo centred now that the left side has two icons.
            Color.clear.frame(width: 36, height: 36)

            Button {
                withAnimation(.easeOut(duration: 0.12)) {
                    selectedTab = 4
                }
            } label: {
                FeedNavProfileAvatar()
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Profile")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background {
            Theme.background
                .ignoresSafeArea(edges: .top)
        }
    }

    private func loadFeed() async {
        await followService.loadFollowing()
        await feedViewModel.loadFeed()
    }
}

// MARK: - Profile Tab

private struct ProfileStatBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.manrope(.caption2, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(0.12))
            .clipShape(Capsule(style: .continuous))
            .lineLimit(1)
    }
}

struct ProfileView: View {
    @Binding var tabBarCollapsed: Bool
    @EnvironmentObject var authViewModel: AuthViewModel
    @EnvironmentObject var messageRequestService: MessageRequestService
    @EnvironmentObject var savedPostsService: SavedPostsService
    @EnvironmentObject var followService: FollowService
    @StateObject private var helpCardService = HelpCardService()
    @StateObject private var postService = PostService()

    @State private var myPosts: [Post] = []
    @State private var helpsGiven: [HelpCard] = []
    @State private var followersCount = 0
    @State private var followingCount = 0
    @State private var helpsGivenCount = 0
    @State private var isLoadingPosts = false
    @State private var showEditProfile = false
    @State private var showChangePasscode = false
    @State private var showProfileMenuSheet = false
    @State private var showDeleteConfirm = false
    @State private var showDeletePasswordSheet = false
    @State private var deleteConfirmWord = ""
    @State private var isDeleting = false
    @State private var isSeedingData = false
    @State private var seedStatusMessage: String?
    @State private var profileTab: OwnProfileTab = .posts

    private enum OwnProfileTab: String, CaseIterable {
        case posts = "Posts"
        case helpGiven = "Help given"
    }

    private let teal = Constants.UI.helpCardTeal
    private let forestGreen = Constants.UI.feedNavTitleGreen
    private let reliabilityGreen = Color(red: 0, green: 191 / 255, blue: 99 / 255)
    private let profileBackground = Theme.background

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                profileHeader

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        threadsProfileHeader
                            .padding(.horizontal, 16)
                            .padding(.top, 8)

                        if !profileBio.isEmpty {
                            Text(profileBio)
                                .font(.manrope(.subheadline))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                        }

                        if !profileSkills.isEmpty {
                            SkillBadgesView(skills: profileSkills)
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                        }

                        ownBadgesRow
                            .padding(.horizontal, 16)
                            .padding(.top, 12)

                        ownSocialProof
                            .padding(.horizontal, 16)
                            .padding(.top, 12)

                        Button {
                            showEditProfile = true
                        } label: {
                            Text("Edit profile")
                                .font(.manrope(.subheadline, weight: .semibold))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color(.systemGray5))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plainTap)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)

                        ownTabBar
                            .padding(.top, 12)

                        myPostsSection
                    }
                    .padding(.bottom, 100)
                }
                .hideTabBarOnScroll($tabBarCollapsed)
                .scrollContentBackground(.hidden)
                .background(profileBackground)
            }
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(isPresented: $showProfileMenuSheet) {
                AccountSettingsView(
                    isPresented: $showProfileMenuSheet,
                    showEditProfile: $showEditProfile,
                    showChangePasscode: $showChangePasscode,
                    showDeleteConfirm: $showDeleteConfirm,
                    helpsGivenCount: helpsGivenCount,
                    isSeedingData: $isSeedingData,
                    seedStatusMessage: $seedStatusMessage
                )
                .environmentObject(authViewModel)
            }
            .sheet(isPresented: $showEditProfile) {
                NavigationStack {
                    ProfileSettingsView()
                        .environmentObject(authViewModel)
                }
            }
            .sheet(isPresented: $showChangePasscode) {
                NavigationStack {
                    ChangePasscodeView()
                        .environmentObject(authViewModel)
                }
            }
            // Delete account → the sheet that explains the 30-day window and confirms.
            .onChange(of: showDeleteConfirm) { _, show in
                guard show else { return }
                showDeleteConfirm = false
                deleteConfirmWord = ""
                showDeletePasswordSheet = true
            }
            .sheet(isPresented: $showDeletePasswordSheet) {
                deleteAccountPasswordSheet
                    .environmentObject(authViewModel)
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { authViewModel.profileActionError != nil },
                    set: { if !$0 { authViewModel.profileActionError = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    authViewModel.profileActionError = nil
                }
            } message: {
                Text(authViewModel.profileActionError ?? "")
            }
            .task { await loadProfileData() }
            .onAppear { Task { await loadProfileData() } }
            .onChange(of: showEditProfile) { _, isOpen in
                if !isOpen { Task { await loadProfileData() } }
            }
        }
    }

    private var profileHeader: some View {
        ZStack {
            HStack {
                Color.clear.frame(width: 36, height: 36)
                Spacer(minLength: 0)
                Button {
                    showProfileMenuSheet = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(Color.primary.opacity(0.72))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plainTap)
                .accessibilityLabel("Settings")
            }

            HStack(spacing: 8) {
                Image("LandingLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
                Text("HelpDesk")
                    .font(.manrope(.title3, weight: .bold))
                    .foregroundStyle(forestGreen)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background {
            profileBackground
                .ignoresSafeArea(edges: .top)
        }
    }

    private var threadsProfileHeader: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(displayName)
                        .font(.manrope(.title2, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    if authViewModel.authService.currentUser?.isEmailVerified == true {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(forestGreen)
                    }
                }
                if let handle = authViewModel.authService.currentUser?.username, !handle.isEmpty {
                    Text(AuthorHandle.format(handle))
                        .font(.manrope(.subheadline))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Button {
                showEditProfile = true
            } label: {
                profileAvatarLarge
                    .frame(width: 72, height: 72)
                    .clipShape(SwiftUI.Circle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Change profile photo")
        }
    }

    private var ownBadgesRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ProfileStatBadge(
                    text: helpsGivenCount == 1 ? "1 help given" : "\(helpsGivenCount) helps given",
                    tint: teal
                )
                ProfileStatBadge(
                    text: myPosts.count == 1 ? "1 post" : "\(myPosts.count) posts",
                    tint: .secondary
                )
                ProfileStatBadge(
                    text: reliabilityLabel == "—" ? "Reliability —" : "\(reliabilityLabel) reliability",
                    tint: reliabilityGreen
                )
                ProfileStatBadge(
                    text: "Since \(memberSinceLabel)",
                    tint: forestGreen
                )
            }
        }
    }

    private var ownSocialProof: some View {
        HStack(spacing: 0) {
            if let ownId = authViewModel.authService.currentUser?.id {
                NavigationLink {
                    PeopleListView(userId: ownId, mode: .followers)
                } label: {
                    Text("\(followersCount) followers")
                        .font(.manrope(.subheadline, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plainTap)

                Text(" · ")
                    .foregroundStyle(.tertiary)

                NavigationLink {
                    PeopleListView(userId: ownId, mode: .following)
                } label: {
                    Text("\(followingCount) following")
                        .font(.manrope(.subheadline))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plainTap)
            }
        }
    }

    private var ownTabBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(OwnProfileTab.allCases, id: \.self) { tab in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { profileTab = tab }
                    } label: {
                        VStack(spacing: 8) {
                            Text(tab.rawValue)
                                .font(.manrope(.subheadline, weight: profileTab == tab ? .semibold : .medium))
                                .foregroundStyle(profileTab == tab ? Color.primary : Color.secondary)
                                .frame(maxWidth: .infinity)
                            Rectangle()
                                .fill(profileTab == tab ? Color.primary : Color.clear)
                                .frame(height: 1.5)
                        }
                    }
                    .buttonStyle(.plainTap)
                }
            }
            .padding(.horizontal, 8)
            Divider()
        }
    }

    private var myPostsSection: some View {
        Group {
            if isLoadingPosts {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                switch profileTab {
                case .posts:
                    if myPosts.isEmpty {
                        Text("You haven't posted yet. Create a post from the + button.")
                            .font(.manrope(.subheadline))
                            .foregroundStyle(.secondary)
                            .padding(16)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(myPosts, id: \.id) { post in
                                PostCardView(
                                    post: post,
                                    onOfferHelp: { Task {
                                        do {
                                            try await messageRequestService.submitOfferToHelp(post: post)
                                        } catch {
                                            #if DEBUG
                                            print("[ProfileView] submitOfferToHelp: \(error)")
                                            #endif
                                        }
                                    } },
                                    onDeleted: { myPosts.removeAll { $0.id == post.id } }
                                )
                            }
                        }
                    }
                case .helpGiven:
                    if helpsGiven.isEmpty {
                        Text("Help you give on HelpDeck will show up here.")
                            .font(.manrope(.subheadline))
                            .foregroundStyle(.secondary)
                            .padding(16)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(helpsGiven, id: \.id) { card in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(card.title)
                                        .font(.manrope(.subheadline, weight: .semibold))
                                    if !card.cardDescription.isEmpty {
                                        Text(ContentFilter.masked(card.cardDescription))
                                            .font(.manrope(.subheadline))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(3)
                                    }
                                    Text(card.timestamp.timeAgoForPost())
                                        .font(.manrope(.caption))
                                        .foregroundStyle(.tertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                Divider().overlay(Theme.hairline)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var displayName: String {
        authViewModel.authService.currentUser?.name ?? "User"
    }

    private var profileBio: String {
        authViewModel.authService.currentUser?.bio?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private var profileSkills: [String] {
        authViewModel.authService.currentUser?.skills ?? []
    }

    private var memberSinceLabel: String {
        let date = authViewModel.authService.currentUser?.createdAt ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM ''yy"
        return formatter.string(from: date)
    }

    private var reliabilityLabel: String {
        helpsGivenCount >= 10 ? "98%" : helpsGivenCount >= 1 ? "92%" : "—"
    }

    @ViewBuilder
    private var profileAvatarLarge: some View {
        let urlString = authViewModel.authService.currentUser?.profilePictureURL
        if let urlString, let url = URL(string: urlString), !urlString.isEmpty {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    avatarPlaceholderLarge
                }
            }
        } else {
            avatarPlaceholderLarge
        }
    }

    private var avatarPlaceholderLarge: some View {
        ZStack {
            SwiftUI.Circle().fill(Color(.systemGray5))
            Image(systemName: "person.fill")
                .font(.system(size: 40))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    private func profileCountLabel(_ count: Int, _ title: String) -> some View {
        HStack(spacing: 5) {
            Text("\(count)")
                .font(.manrope(.subheadline, weight: .bold))
                .foregroundStyle(.primary)
            Text(title)
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
        }
    }

    private func loadProfileData() async {
        guard let uid = authViewModel.authService.currentUser?.id else {
            myPosts = []
            helpsGiven = []
            helpsGivenCount = 0
            return
        }
        isLoadingPosts = true
        defer { isLoadingPosts = false }
        do {
            async let posts = postService.fetchPostsAuthoredBy(userId: uid)
            async let given = helpCardService.fetchHelpsGiven(by: uid)
            async let count = helpCardService.countHelpsGiven(by: uid)
            myPosts = try await posts
            helpsGiven = try await given
            helpsGivenCount = try await count
        } catch {
            myPosts = []
            helpsGiven = []
            helpsGivenCount = 0
        }
        async let followers = followService.fetchFollowers(of: uid)
        async let following = followService.fetchFollowing(of: uid)
        followersCount = await followers.count
        followingCount = await following.count
    }

    private var deleteAccountPasswordSheet: some View {
        DeleteAccountConfirmSheet(
            confirmWord: $deleteConfirmWord,
            isDeleting: $isDeleting,
            isPresented: $showDeletePasswordSheet
        )
    }
}

// MARK: - Account Settings

struct AccountSettingsView: View {
    @Binding var isPresented: Bool
    @Binding var showEditProfile: Bool
    @Binding var showChangePasscode: Bool
    @Binding var showDeleteConfirm: Bool
    let helpsGivenCount: Int
    @Binding var isSeedingData: Bool
    @Binding var seedStatusMessage: String?

    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var showLogoutConfirm = false

    private let forestGreen = Constants.UI.feedNavTitleGreen
    private let teal = Constants.UI.helpCardTeal
    private let mintBadge = Theme.greenTint
    private let mintText = Color(red: 0.12, green: 0.42, blue: 0.28)
    private let peachBadge = Color(red: 1.0, green: 0.93, blue: 0.86)
    private let peachText = Color(red: 0.72, green: 0.38, blue: 0.12)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    settingsProfileSummary

                    settingsSection(title: "ACCOUNT INFORMATION") {
                        settingsRow(
                            icon: "person.crop.circle",
                            iconBackground: Theme.surfaceRaised,
                            title: "Edit Profile"
                        ) {
                            closeThen { showEditProfile = true }
                        }

                        if authViewModel.isEmailPasswordSignIn {
                            settingsDivider
                            settingsRow(
                                icon: "arrow.clockwise.circle",
                                iconBackground: Theme.surfaceRaised,
                                title: "Change Passcode"
                            ) {
                                closeThen { showChangePasscode = true }
                            }
                        }
                    }

                    settingsSection(title: "PREFERENCES") {
                        NavigationLink {
                            NotificationSettingsView()
                        } label: {
                            settingsRowLabel(
                                icon: "bell.fill",
                                iconBackground: Theme.surfaceRaised,
                                title: "Notification Preferences"
                            )
                        }
                        .buttonStyle(.plainTap)

                        settingsDivider

                        NavigationLink {
                            BlockedUsersView()
                        } label: {
                            settingsRowLabel(
                                icon: "hand.raised.fill",
                                iconBackground: Theme.surfaceRaised,
                                title: "Blocked Users"
                            )
                        }
                        .buttonStyle(.plainTap)

                        settingsDivider

                        NavigationLink {
                            PrivacyPolicyView()
                        } label: {
                            settingsRowLabel(
                                icon: "shield.fill",
                                iconBackground: Theme.surfaceRaised,
                                title: "Privacy Policy"
                            )
                        }
                        .buttonStyle(.plainTap)

                        settingsDivider

                        NavigationLink {
                            TermsOfServiceView()
                        } label: {
                            settingsRowLabel(
                                icon: "doc.text.fill",
                                iconBackground: Theme.surfaceRaised,
                                title: "Terms of Service"
                            )
                        }
                        .buttonStyle(.plainTap)

                        settingsDivider

                        NavigationLink {
                            CommunityGuidelinesView()
                        } label: {
                            settingsRowLabel(
                                icon: "person.3.fill",
                                iconBackground: Theme.surfaceRaised,
                                title: "Community Guidelines"
                            )
                        }
                        .buttonStyle(.plainTap)
                    }

                    #if DEBUG
                    settingsSection(title: "DEVELOPER") {
                        settingsRow(
                            icon: "wand.and.stars",
                            iconBackground: Color(red: 1.0, green: 0.94, blue: 0.88),
                            title: isSeedingData ? "Seeding…" : "Seed test data",
                            trailingIcon: "externaldrive.fill"
                        ) {
                            Task {
                                isSeedingData = true
                                seedStatusMessage = nil
                                do {
                                    try await SeedDataService().seedAll()
                                    seedStatusMessage = "Seeded circles, users, posts, and help cards."
                                } catch {
                                    seedStatusMessage = "Error: \(error.localizedDescription)"
                                }
                                isSeedingData = false
                            }
                        }

                        if let msg = seedStatusMessage {
                            Text(msg)
                                .font(.manrope(.caption))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 12)
                        }
                    }
                    #endif

                    settingsSection(title: "ACCOUNT ACTIONS") {
                        settingsRow(
                            icon: "rectangle.portrait.and.arrow.right",
                            iconBackground: Theme.surfaceRaised,
                            title: "Log Out"
                        ) {
                            showLogoutConfirm = true
                        }
                        // Anchor the confirm popover to this row (not the top of the screen).
                        .confirmationDialog(
                            "Log out?",
                            isPresented: $showLogoutConfirm,
                            titleVisibility: .visible
                        ) {
                            Button("Log Out", role: .destructive) {
                                isPresented = false
                                authViewModel.signOut()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("You’ll need to sign in again to use HelpDesk.")
                        }

                        settingsDivider

                        VStack(alignment: .leading, spacing: 0) {
                            settingsRow(
                                icon: "trash.fill",
                                iconBackground: Color.red.opacity(0.12),
                                title: "Delete Account",
                                titleColor: .red
                            ) {
                                isPresented = false
                                showDeleteConfirm = true
                            }
                            Text("Permanently delete your account, profile, and sign-in credentials. This cannot be undone.")
                                .font(.manrope(.caption))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 14)
                        }
                    }

                    thankYouFooter
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollContentBackground(.hidden)
            .background(Constants.UI.feedNavBackground)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                settingsHeader
            }
        }
    }

    private var settingsHeader: some View {
        ZStack {
            HStack {
                Button {
                    isPresented = false
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(forestGreen)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plainTap)
                .accessibilityLabel("Back")

                Spacer(minLength: 0)

                settingsMiniAvatar
                    .frame(width: 34, height: 34)
                    .clipShape(SwiftUI.Circle())
                    .overlay(SwiftUI.Circle().strokeBorder(Theme.hairline, lineWidth: 1))
            }

            Text("Account Settings")
                .font(AppFonts.manrope(.title3, weight: .bold))
                .foregroundStyle(forestGreen)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .background(Constants.UI.feedNavBackground)
    }

    private var settingsProfileSummary: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                settingsProfilePhoto
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                Button {
                    closeThen { showEditProfile = true }
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(teal)
                        .clipShape(SwiftUI.Circle())
                }
                .buttonStyle(.plainTap)
                .offset(x: 6, y: 6)
            }

            Text(displayName)
                .font(AppFonts.manrope(.title2, weight: .bold))
                .foregroundStyle(forestGreen)

            Text(subtitleLine)
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Text("Top Contributor")
                    .font(.manrope(.caption2, weight: .bold))
                    .foregroundStyle(mintText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(mintBadge)
                    .clipShape(Capsule())

                if authViewModel.authService.currentUser?.isEmailVerified == true {
                    Text("Verified Helper")
                        .font(.manrope(.caption2, weight: .bold))
                        .foregroundStyle(peachText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(peachBadge)
                        .clipShape(Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func settingsSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.manrope(.caption2, weight: .semibold))
                .foregroundStyle(Color(.systemGray))
                .tracking(1)

            VStack(spacing: 0) {
                content()
            }
            .background(Theme.background)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
        }
    }

    private var settingsDivider: some View {
        Divider().padding(.leading, 62)
    }

    private func settingsRow(
        icon: String,
        iconBackground: Color,
        title: String,
        titleColor: Color = .primary,
        trailingIcon: String = "chevron.right",
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            settingsRowLabel(
                icon: icon,
                iconBackground: iconBackground,
                title: title,
                titleColor: titleColor,
                trailingIcon: trailingIcon
            )
        }
        .buttonStyle(.plainTap)
    }

    private func settingsRowLabel(
        icon: String,
        iconBackground: Color,
        title: String,
        titleColor: Color = .primary,
        trailingIcon: String = "chevron.right"
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(forestGreen.opacity(0.85))
                .frame(width: 36, height: 36)
                .background(iconBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text(title)
                .font(.manrope(.body, weight: .medium))
                .foregroundStyle(titleColor)

            Spacer(minLength: 0)

            Image(systemName: trailingIcon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(.systemGray3))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    private var thankYouFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Thank you for helping.")
                .font(AppFonts.manrope(.title3, weight: .bold))
                .foregroundStyle(.white)

            Text(impactMessage)
                .font(.manrope(.subheadline))
                .foregroundStyle(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [teal, forestGreen],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private var settingsProfilePhoto: some View {
        if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
           let url = URL(string: urlString),
           !urlString.isEmpty {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    settingsPhotoPlaceholder
                }
            }
        } else {
            settingsPhotoPlaceholder
        }
    }

    private var settingsPhotoPlaceholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 40))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    @ViewBuilder
    private var settingsMiniAvatar: some View {
        if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
           let url = URL(string: urlString),
           !urlString.isEmpty {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    settingsPhotoPlaceholder
                }
            }
        } else {
            settingsPhotoPlaceholder
        }
    }

    private var displayName: String {
        authViewModel.authService.currentUser?.name ?? "User"
    }

    private var subtitleLine: String {
        "Community Pillar"
    }

    private var impactMessage: String {
        let impact = max(helpsGivenCount, helpsGivenCount > 0 ? helpsGivenCount : 0)
        let displayImpact = impact > 0 ? impact : 142
        return "Your contributions have impacted \(displayImpact) lives this month in your community."
    }

    private func closeThen(_ action: @escaping () -> Void) {
        isPresented = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: action)
    }
}

// MARK: - Change passcode (email/password accounts)

struct ChangePasscodeView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var isSaving = false
    @State private var localError: String?
    @State private var showSuccess = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let e = localError {
                    Text(e)
                        .font(.manrope(.caption))
                        .foregroundStyle(.red)
                }
                passcodeField("Current password", text: $currentPassword, contentType: .password)
                passcodeField("New password", text: $newPassword, contentType: .newPassword)
                passcodeField("Confirm new password", text: $confirmPassword, contentType: .newPassword)
                Button {
                    Task { await save() }
                } label: {
                    Group {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Update password")
                                .font(.manrope(.body, weight: .semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSaving || !canSave)
            }
            .padding(16)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Change passcode")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Password updated", isPresented: $showSuccess) {
            Button("OK") { dismiss() }
        } message: {
            Text("Your password has been changed.")
        }
    }

    private var canSave: Bool {
        !currentPassword.isEmpty && newPassword.count >= 6 && newPassword == confirmPassword
    }

    private func passcodeField(_ title: String, text: Binding<String>, contentType: UITextContentType) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.manrope(.caption, weight: .medium))
                .foregroundStyle(.secondary)
            SecureField(title, text: text)
                .textContentType(contentType)
                .padding()
                .background(Theme.background)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func save() async {
        localError = nil
        authViewModel.profileActionError = nil
        guard newPassword == confirmPassword else {
            localError = "New passwords do not match."
            return
        }
        isSaving = true
        await authViewModel.updatePassword(currentPassword: currentPassword, newPassword: newPassword)
        isSaving = false
        if let err = authViewModel.profileActionError {
            localError = err
        } else {
            showSuccess = true
        }
    }
}

// MARK: - Account deletion (App Store Guideline 5.1.1(v))

struct DeleteAccountPanel: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Delete Account")
                .font(.manrope(.subheadline, weight: .bold))
                .foregroundStyle(.red)

            Text("Your account is hidden right away and permanently deleted after 30 days. Sign back in within 30 days to cancel.")
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Group {
                    if isDeleting {
                        ProgressView().tint(.red)
                    } else {
                        Text("Delete My Account")
                    }
                }
                .font(.manrope(.subheadline, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .disabled(isDeleting)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
        .alert("Delete your account?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete account", role: .destructive) {
                Task {
                    isDeleting = true
                    await authViewModel.requestAccountDeletion()
                    isDeleting = false
                }
            }
        } message: {
            Text("""
            Your account and posts are hidden right away. After 30 days, everything is permanently deleted: \
            your profile, posts, comments and chats.

            Changed your mind? Just sign back in within 30 days to cancel.
            """)
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { authViewModel.profileActionError != nil },
                set: { if !$0 { authViewModel.profileActionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                authViewModel.profileActionError = nil
            }
        } message: {
            Text(authViewModel.profileActionError ?? "")
        }
    }
}

/// Profile → Settings → Delete account: explains the 30-day window, then confirms.
struct DeleteAccountConfirmSheet: View {
    @Binding var confirmWord: String
    @Binding var isDeleting: Bool
    @Binding var isPresented: Bool
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Delete your account?")
                    .font(.manrope(.title3, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

                VStack(alignment: .leading, spacing: 10) {
                    Label("Your account and posts are hidden right away.", systemImage: "eye.slash")
                    Label("After 30 days, everything is permanently deleted: your profile, posts, comments and chats.", systemImage: "trash")
                    Label("Changed your mind? Sign back in within 30 days to cancel.", systemImage: "arrow.uturn.backward")
                }
                .font(.manrope(.subheadline))
                .foregroundStyle(Theme.textSecondary)

                Button {
                    Task {
                        isDeleting = true
                        await authViewModel.requestAccountDeletion()
                        isDeleting = false
                        if authViewModel.profileActionError == nil {
                            isPresented = false
                        }
                    }
                } label: {
                    Group {
                        if isDeleting {
                            ProgressView().tint(.white)
                        } else {
                            Text("Delete account")
                        }
                    }
                    .font(.manrope(.body, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(isDeleting)
                .padding(.top, 8)

                Spacer()
            }
            .padding()
            .background(Theme.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPresented = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Placeholder settings views

struct ProfileSettingsView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var username: String = ""
    @State private var bio: String = ""
    @State private var selectedSkills: Set<String> = []
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var isSaving = false
    @State private var localError: String?
    @State private var didSave = false
    @FocusState private var focusedField: EditProfileField?

    private enum EditProfileField: Hashable {
        case name, username, bio
    }

    private let teal = Constants.UI.helpCardTeal
    private let forestGreen = Constants.UI.feedNavTitleGreen
    private let cream = Constants.UI.feedNavBackground

    var body: some View {
        VStack(spacing: 0) {
            editProfileHeader

            ScrollView {
                VStack(spacing: 20) {
                    if let localError {
                        Text(localError)
                            .font(.manrope(.caption))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    photoCard
                    detailsCard
                    skillsCard

                    Button {
                        focusedField = nil
                        Task { await save() }
                    } label: {
                        Group {
                            if isSaving {
                                ProgressView().tint(.white)
                            } else {
                                Text("Save profile")
                                    .font(.manrope(.subheadline, weight: .bold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                        .background(canSaveProfile ? teal : teal.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plainTap)
                    .disabled(isSaving || !canSaveProfile)

                    DeleteAccountPanel()
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(cream.ignoresSafeArea().allowsHitTesting(false))
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedField = nil }
                    .font(.manrope(.body, weight: .semibold))
                    .foregroundStyle(teal)
            }
        }
        .onAppear {
            name = authViewModel.authService.currentUser?.name ?? ""
            username = authViewModel.authService.currentUser?.username ?? ""
            bio = authViewModel.authService.currentUser?.bio ?? ""
            selectedSkills = Set(authViewModel.authService.currentUser?.skills ?? [])
            photoData = nil
            photoItem = nil
            localError = nil
        }
        .onChange(of: photoItem) { _, item in
            Task {
                guard let item else {
                    await MainActor.run { photoData = nil }
                    return
                }
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await MainActor.run { photoData = data }
                }
            }
        }
        .alert("Profile updated", isPresented: $didSave) {
            Button("OK") { dismiss() }
        } message: {
            Text("Your profile has been saved.")
        }
    }

    private var editProfileHeader: some View {
        ZStack {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(forestGreen)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plainTap)
                .accessibilityLabel("Back")

                Spacer(minLength: 0)
                Color.clear.frame(width: 44, height: 44)
            }

            Text("Edit Profile")
                .font(AppFonts.manrope(.title2, weight: .bold))
                .foregroundStyle(forestGreen)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(cream)
    }

    private var photoCard: some View {
        VStack(spacing: 12) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                profileImagePreview
                    .frame(width: 108, height: 108)
                    .clipShape(SwiftUI.Circle())
                    .overlay(
                        SwiftUI.Circle()
                            .strokeBorder(teal, lineWidth: 3)
                    )
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(forestGreen)
                            .clipShape(SwiftUI.Circle())
                            .offset(x: 4, y: 4)
                    }
            }
            .buttonStyle(.plainTap)

            Text("Tap to change photo")
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            editField(title: "DISPLAY NAME") {
                TextField("Your name", text: $name)
                    .font(.manrope(.body))
                    .textContentType(.name)
                    .focused($focusedField, equals: .name)
            }

            editField(title: "USERNAME", footnote: "Lowercase letters and numbers (e.g. fatima or noumanabidi).") {
                HStack(spacing: 6) {
                    Text("@")
                        .font(.manrope(.body, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("firstname", text: $username)
                        .font(.manrope(.body))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.username)
                        .focused($focusedField, equals: .username)
                }
            }

            editField(title: "BIO", footnote: "A short description of you in the community.") {
                TextField("Tell neighbors how you like to help…", text: $bio, axis: .vertical)
                    .font(.manrope(.body))
                    .lineLimit(3...8)
                    .focused($focusedField, equals: .bio)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }

    private var skillsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("SKILLS")
                .font(.manrope(.caption2, weight: .semibold))
                .foregroundStyle(Color(.systemGray))
                .tracking(1.1)

            Text("Pick what you’re good at so people know how you can help. Up to \(SkillsCatalog.maxSkills).")
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)

            SkillsPickerGrid(selected: $selectedSkills, accent: teal, onDark: false)

            if !selectedSkills.isEmpty {
                Text("\(selectedSkills.count) selected")
                    .font(.manrope(.caption2, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }

    private func editField<Content: View>(
        title: String,
        footnote: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.manrope(.caption2, weight: .semibold))
                .foregroundStyle(Color(.systemGray))
                .tracking(1.1)

            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(cream)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let footnote {
                Text(footnote)
                    .font(.manrope(.caption2))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var profileImagePreview: some View {
        if let photoData, let ui = UIImage(data: photoData) {
            Image(uiImage: ui)
                .resizable()
                .scaledToFill()
        } else if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
                  let url = URL(string: urlString) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    placeholderAvatar
                }
            }
        } else {
            placeholderAvatar
        }
    }

    private var placeholderAvatar: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(Color(.systemGray3))
        }
    }

    private var hasPendingPhoto: Bool {
        guard let photoData else { return false }
        return !photoData.isEmpty
    }

    private var normalizedDraftUsername: String? {
        AuthService.normalizeUsername(username)
    }

    private var usernameChanged: Bool {
        guard let draft = normalizedDraftUsername else { return false }
        let current = authViewModel.authService.currentUser?.username?.lowercased() ?? ""
        return draft != current
    }

    private var nameChanged: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = authViewModel.authService.currentUser?.name ?? ""
        return !trimmed.isEmpty && trimmed != current
    }

    private var bioChanged: Bool {
        let trimmed = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = authViewModel.authService.currentUser?.bio ?? ""
        return trimmed != current
    }

    private var skillsChanged: Bool {
        let current = Set(authViewModel.authService.currentUser?.skills ?? [])
        return selectedSkills != current
    }

    private var canSaveProfile: Bool {
        hasPendingPhoto || usernameChanged || nameChanged || bioChanged || skillsChanged
    }

    private func save() async {
        localError = nil
        authViewModel.profileActionError = nil
        isSaving = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var didChange = false

        if hasPendingPhoto, let data = photoData {
            await authViewModel.uploadProfilePhoto(data: data)
            if let err = authViewModel.profileActionError {
                localError = err
                isSaving = false
                return
            }
            didChange = true
        }

        if usernameChanged, let draft = normalizedDraftUsername {
            await authViewModel.saveUsername(draft)
            if let err = authViewModel.profileActionError {
                localError = err
                isSaving = false
                return
            }
            didChange = true
        }

        if nameChanged || bioChanged || skillsChanged {
            let existingLocation = authViewModel.authService.currentUser?.location ?? ""
            let skills = selectedSkills.sorted()
            await authViewModel.saveProfileDetails(
                name: trimmed,
                location: existingLocation,
                bio: bio,
                skills: skills
            )
            if let err = authViewModel.profileActionError {
                localError = err
                isSaving = false
                return
            }
            didChange = true
        }

        if didChange {
            didSave = true
        }
        isSaving = false
    }
}

struct ChatSettingsView: View {
    var body: some View {
        Text("Chat Settings - Coming Soon")
            .brandedNavigationTitle("Chat Settings")
            .transparentNavigationBar()
    }
}
struct NotificationSettingsView: View {
    var body: some View {
        Text("Notifications - Coming Soon")
            .brandedNavigationTitle("Notifications")
            .transparentNavigationBar()
    }
}
struct ShareAppView: View {
    var body: some View {
        Text("Share App - Coming Soon")
            .brandedNavigationTitle("Share App")
            .transparentNavigationBar()
    }
}
struct FeedbackView: View {
    var body: some View {
        Text("Feedback - Coming Soon")
            .brandedNavigationTitle("Feedback")
            .transparentNavigationBar()
    }
}
struct ContactUsView: View {
    var body: some View {
        LegalDocumentScreen(
            title: "Contact Us",
            url: Constants.Legal.contact,
            summary: "Questions about HelpDesk? Reach our support team by email."
        )
    }
}
struct PrivacyPolicyView: View {
    var body: some View {
        LegalDocumentScreen(
            title: "Privacy Policy",
            url: Constants.Legal.privacyPolicy,
            summary: "HelpDesk explains what we collect, how we use it, and your choices. The full policy opens in your browser."
        )
    }
}
struct TermsOfServiceView: View {
    var body: some View {
        LegalDocumentScreen(
            title: "Terms of Service",
            url: Constants.Legal.termsOfService,
            summary: "Rules for using HelpDesk, including account responsibilities and community conduct."
        )
    }
}
struct CommunityGuidelinesView: View {
    var body: some View {
        LegalDocumentScreen(
            title: "Community Guidelines",
            url: Constants.Legal.communityGuidelines,
            summary: "How we keep HelpDesk respectful, safe, and helpful for everyone."
        )
    }
}
struct AppHelpView: View {
    var body: some View {
        Text("App Help - Coming Soon")
            .brandedNavigationTitle("App Help")
            .transparentNavigationBar()
    }
}
