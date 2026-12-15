//
//  CircleFeedView.swift
//  Helpdecks
//
//  Group page: full-bleed banner with overlaid back button, big Join button
//  below it, a Facebook-style composer row, then the group's posts.
//

import SwiftUI
import HelpDeskFonts

struct CircleFeedView: View {
    let circle: Circle
    @StateObject private var feedViewModel = FeedViewModel()
    @EnvironmentObject var followService: FollowService
    @EnvironmentObject var joinedCirclesStore: JoinedCirclesStore
    @EnvironmentObject var messageRequestService: MessageRequestService
    @EnvironmentObject var authViewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showCreateGroupPost = false

    private let teal = Constants.UI.helpCardTeal

    private var isJoined: Bool {
        joinedCirclesStore.isJoined(circle.id)
    }

    var body: some View {
        feedTab
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: Constants.UI.feedListBackground))
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle("")
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                await feedViewModel.loadCircleFeed(circleId: circle.id, circleName: circle.name)
            }
            .fullScreenCover(isPresented: $showCreateGroupPost) {
                CreatePostFullPageView(
                    isPresented: $showCreateGroupPost,
                    preselectedGroup: PostableGroup(id: circle.id, name: circle.name, country: circle.country)
                )
                .environmentObject(feedViewModel)
            }
            .onChange(of: showCreateGroupPost) { _, isShowing in
                if !isShowing {
                    Task {
                        await feedViewModel.loadCircleFeed(circleId: circle.id, circleName: circle.name)
                    }
                }
            }
    }

    // MARK: - Page

    private var feedTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                bannerWithBackButton

                joinGroupButton
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                composerRow
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 6)

                if feedViewModel.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 32)
                } else if feedViewModel.posts.isEmpty {
                    emptyFeedState
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(feedViewModel.posts, id: \.id) { post in
                            PostCardView(
                                post: post,
                                onOfferHelp: { Task {
                                    do {
                                        try await messageRequestService.submitOfferToHelp(post: post)
                                    } catch {
                                        #if DEBUG
                                        print("[CircleFeedView] submitOfferToHelp: \(error)")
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
        .background(Color(uiColor: Constants.UI.feedListBackground))
        .refreshable {
            await feedViewModel.loadCircleFeed(circleId: circle.id, circleName: circle.name)
        }
    }

    private var bannerWithBackButton: some View {
        ZStack(alignment: .topLeading) {
            CircleGroupPageHeaderCard(
                circle: circle,
                isJoined: isJoined,
                onToggleJoin: {
                    let joining = !isJoined
                    joinedCirclesStore.toggle(circle.id)
                    circle.followerCount = max(0, circle.followerCount + (joining ? 1 : -1))
                }
            )

            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.black.opacity(0.35))
                    .clipShape(SwiftUI.Circle())
            }
            .buttonStyle(.plainTap)
            .padding(.leading, 12)
            .padding(.top, 10)
            .accessibilityLabel("Back")
        }
    }

    private var joinGroupButton: some View {
        Button {
            let joining = !isJoined
            joinedCirclesStore.toggle(circle.id)
            circle.followerCount = max(0, circle.followerCount + (joining ? 1 : -1))
        } label: {
            HStack(spacing: 8) {
                if isJoined {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                }
                Text(isJoined ? "Joined" : "Join group")
                    .font(.manrope(.body, weight: .bold))
            }
            .foregroundStyle(isJoined ? Color.primary : .white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(isJoined ? Color(.systemGray5) : teal)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel(isJoined ? "Leave \(circle.name)" : "Join \(circle.name)")
    }

    private var composerRow: some View {
        HStack(spacing: 10) {
            composerAvatar

            Button {
                showCreateGroupPost = true
            } label: {
                Text("Post in \(circle.name)…")
                    .font(.manrope(.body))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Theme.surfaceRaised)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Create a post in \(circle.name)")
        }
    }

    @ViewBuilder
    private var composerAvatar: some View {
        Group {
            if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
               let url = URL(string: urlString),
               !urlString.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        composerAvatarPlaceholder
                    }
                }
            } else {
                composerAvatarPlaceholder
            }
        }
        .frame(width: 38, height: 38)
        .clipShape(SwiftUI.Circle())
    }

    private var composerAvatarPlaceholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 16))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    private var emptyFeedState: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text("No posts in \(circle.name) yet.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

/// Loads a full `Circle` from a linked id/name, then shows `CircleFeedView`.
struct CircleFeedLinkDestination: View {
    let linked: LinkedCircle
    @State private var circle: Circle?
    @State private var loadFailed = false
    @StateObject private var circleService = CircleService()

    var body: some View {
        Group {
            if let circle {
                CircleFeedView(circle: circle)
            } else if loadFailed {
                VStack(spacing: 12) {
                    Text("Couldn’t open this group")
                        .font(.manrope(.headline, weight: .bold))
                    Text(linked.name)
                        .font(.manrope(.subheadline))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: Constants.UI.feedListBackground))
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: Constants.UI.feedListBackground))
            }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            if let fetched = try await circleService.fetchCircle(id: linked.id) {
                circle = fetched
                return
            }
        } catch {
            #if DEBUG
            print("[CircleFeedLinkDestination] fetch: \(error)")
            #endif
        }
        let name = linked.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !linked.id.isEmpty {
            circle = Circle(id: linked.id, name: name.isEmpty ? "Group" : name, groupType: "location")
        } else {
            loadFailed = true
        }
    }
}
