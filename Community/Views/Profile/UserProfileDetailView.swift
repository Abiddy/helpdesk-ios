//
//  UserProfileDetailView.swift
//  Helpdecks
//
//  Threads-style profile: name + avatar, handle, bio, skill badges, follow, Posts | Help given.
//

import SwiftUI
import FirebaseAuth
import HelpDeskFonts

struct UserProfileDetailView: View {
    let userId: String
    var fallbackName: String = "User"
    var fallbackProfilePic: String? = nil

    @EnvironmentObject private var authViewModel: AuthViewModel
    @EnvironmentObject private var messageRequestService: MessageRequestService
    @EnvironmentObject private var savedPostsService: SavedPostsService
    @EnvironmentObject var followService: FollowService
    @Environment(\.dismiss) private var dismiss

    @StateObject private var helpCardService = HelpCardService()
    @StateObject private var postService = PostService()

    @State private var profileUser: User?
    @State private var userPosts: [Post] = []
    @State private var helpsGiven: [HelpCard] = []
    @State private var helpsGivenCount = 0
    @State private var isLoading = true
    @State private var showEditProfile = false
    @State private var followersCount = 0
    @State private var followingCount = 0
    @State private var profileTab: ProfileContentTab = .posts

    private let teal = Constants.UI.helpCardTeal
    private let forestGreen = Constants.UI.feedNavTitleGreen

    private enum ProfileContentTab: String, CaseIterable {
        case posts = "Posts"
        case helpGiven = "Help given"
    }

    private var isOwnProfile: Bool {
        Auth.auth().currentUser?.uid == userId
    }

    private var displayName: String {
        let trimmed = profileUser?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { return trimmed }
        let fallback = fallbackName.trimmingCharacters(in: .whitespacesAndNewlines)
        return fallback.isEmpty ? "User" : fallback
    }

    private var profilePictureURL: String? {
        if let url = profileUser?.profilePictureURL, !url.isEmpty { return url }
        if let url = fallbackProfilePic, !url.isEmpty { return url }
        return nil
    }

    private var handleText: String {
        if let handle = profileUser?.username, !handle.isEmpty {
            return AuthorHandle.format(handle)
        }
        return ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                profileHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                if !profileBio.isEmpty {
                    Text(ContentFilter.masked(profileBio))
                        .font(.manrope(.subheadline))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                }

                if !profileSkills.isEmpty {
                    SkillBadgesView(skills: profileSkills)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                }

                badgesRow
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                socialProofRow
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                actionButtons
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 8)

                tabBar
                    .padding(.top, 4)

                contentSection
            }
            .padding(.bottom, 28)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !isOwnProfile {
                    ModerationMenuButton(
                        target: ModerationTarget(
                            contentType: .user,
                            contentId: userId,
                            authorId: userId,
                            authorName: displayName,
                            contentText: [profileUser?.username, profileBio].compactMap { $0 }.joined(separator: "\n")
                        ),
                        onBlocked: { dismiss() }
                    )
                }
            }
        }
        .sheet(isPresented: $showEditProfile) {
            NavigationStack {
                ProfileSettingsView()
                    .environmentObject(authViewModel)
            }
        }
        .task { await loadProfileData() }
        .onChange(of: showEditProfile) { _, isOpen in
            if !isOpen { Task { await loadProfileData() } }
        }
    }

    // MARK: - Header (name left, avatar right)

    private var profileHeader: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(displayName)
                        .font(.manrope(.title2, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if profileUser?.isEmailVerified == true {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(forestGreen)
                    }
                }

                if !handleText.isEmpty {
                    Text(handleText)
                        .font(.manrope(.subheadline))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            profileAvatarLarge
                .frame(width: 72, height: 72)
                .clipShape(SwiftUI.Circle())
        }
    }

    private var badgesRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                profilePill(
                    icon: "hand.wave.fill",
                    text: helpsGivenCount == 1 ? "1 help given" : "\(helpsGivenCount) helps given",
                    accent: teal
                )
                profilePill(
                    icon: "doc.text",
                    text: userPosts.count == 1 ? "1 post" : "\(userPosts.count) posts",
                    accent: .secondary
                )
                if reliabilityLabel != "—" {
                    profilePill(
                        icon: "chart.line.uptrend.xyaxis",
                        text: "\(reliabilityLabel)% reliability",
                        accent: Color(red: 0, green: 191 / 255, blue: 99 / 255)
                    )
                }
                profilePill(
                    icon: "calendar",
                    text: "Since \(memberSinceLabel)",
                    accent: .secondary
                )
            }
        }
    }

    private func profilePill(icon: String, text: String, accent: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
            Text(text)
                .font(.manrope(.caption, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Theme.surfaceRaised)
        .clipShape(Capsule(style: .continuous))
    }

    private var socialProofRow: some View {
        HStack(spacing: 0) {
            NavigationLink {
                PeopleListView(userId: userId, mode: .followers)
            } label: {
                Text("\(followersCount) followers")
                    .font(.manrope(.subheadline, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plainTap)

            Text(" · ")
                .font(.manrope(.subheadline))
                .foregroundStyle(.tertiary)

            Text(helpsGivenCount == 1 ? "1 help given" : "\(helpsGivenCount) helps given")
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
        }
    }

    private var actionButtons: some View {
        Group {
            if isOwnProfile {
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
            } else {
                Button {
                    Task { await toggleFollow() }
                } label: {
                    Text(followService.isFollowing(userId) ? "Following" : "Follow")
                        .font(.manrope(.subheadline, weight: .semibold))
                        .foregroundStyle(followService.isFollowing(userId) ? Theme.textPrimary : Color.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(followService.isFollowing(userId) ? Theme.surfaceRaised : Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plainTap)
            }
        }
    }

    private var tabBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(ProfileContentTab.allCases, id: \.self) { tab in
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

    @ViewBuilder
    private var contentSection: some View {
        if isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
        } else {
            switch profileTab {
            case .posts:
                if userPosts.isEmpty {
                    emptyState(
                        isOwnProfile
                            ? "You haven’t posted yet. Create a post from the + button."
                            : "\(displayName) hasn’t posted yet."
                    )
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(userPosts, id: \.id) { post in
                            PostCardView(
                                post: post,
                                onOfferHelp: { Task {
                                    do {
                                        try await messageRequestService.submitOfferToHelp(post: post)
                                    } catch {
                                        #if DEBUG
                                        print("[UserProfileDetailView] submitOfferToHelp: \(error)")
                                        #endif
                                    }
                                } },
                                onDeleted: { userPosts.removeAll { $0.id == post.id } }
                            )
                        }
                    }
                }
            case .helpGiven:
                if helpsGiven.isEmpty {
                    emptyState(
                        isOwnProfile
                            ? "Help you give on HelpDeck will show up here."
                            : "No help given yet."
                    )
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(helpsGiven, id: \.id) { card in
                            helpGivenRow(card)
                        }
                    }
                }
            }
        }
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.manrope(.subheadline))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
    }

    private func helpGivenRow(_ card: HelpCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                Group {
                    if let pic = card.authorProfilePic, !pic.isEmpty, let url = URL(string: pic) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color(.systemGray5)
                        }
                    } else {
                        Color(.systemGray5)
                    }
                }
                .frame(width: 36, height: 36)
                .clipShape(SwiftUI.Circle())

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(card.authorUsername.map(AuthorHandle.format) ?? card.authorName)
                            .font(.manrope(.subheadline, weight: .bold))
                        Text(card.timestamp.timeAgoForPost())
                            .font(.manrope(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Text(card.title)
                        .font(.manrope(.subheadline, weight: .semibold))
                    if !card.cardDescription.isEmpty {
                        Text(ContentFilter.masked(card.cardDescription))
                            .font(.manrope(.subheadline))
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                    Text("Helped")
                        .font(.manrope(.caption2, weight: .semibold))
                        .foregroundStyle(teal)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().overlay(Theme.hairline)
        }
    }

    private func toggleFollow() async {
        let wasFollowing = followService.isFollowing(userId)
        await followService.toggleFollow(userId)
        followersCount = max(0, followersCount + (wasFollowing ? -1 : 1))
    }

    private var profileBio: String {
        profileUser?.bio?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private var profileSkills: [String] {
        profileUser?.skills ?? []
    }

    private var memberSinceLabel: String {
        let date = profileUser?.createdAt ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM ''yy"
        return formatter.string(from: date)
    }

    private var reliabilityLabel: String {
        helpsGivenCount >= 10 ? "98" : helpsGivenCount >= 1 ? "92" : "—"
    }

    @ViewBuilder
    private var profileAvatarLarge: some View {
        if let urlString = profilePictureURL, let url = URL(string: urlString) {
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
                .font(.system(size: 28))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    private func loadProfileData() async {
        isLoading = true
        defer { isLoading = false }

        do {
            profileUser = try await authViewModel.authService.fetchUserProfile(userId: userId)
        } catch {
            profileUser = nil
        }

        do {
            async let posts = postService.fetchPostsAuthoredBy(userId: userId)
            async let given = helpCardService.fetchHelpsGiven(by: userId)
            async let count = helpCardService.countHelpsGiven(by: userId)
            userPosts = try await posts
            helpsGiven = try await given
            helpsGivenCount = try await count
        } catch {
            userPosts = []
            helpsGiven = []
            helpsGivenCount = 0
        }

        async let followers = followService.fetchFollowers(of: userId)
        async let following = followService.fetchFollowing(of: userId)
        followersCount = await followers.count
        followingCount = await following.count
    }
}

// MARK: - People list (followers / following)

struct PeopleListView: View {
    enum Mode {
        case followers, following

        var title: String {
            switch self {
            case .followers: return "Followers"
            case .following: return "Following"
            }
        }

        var emptyText: String {
            switch self {
            case .followers: return "No followers yet."
            case .following: return "Not following anyone yet."
            }
        }
    }

    let userId: String
    let mode: Mode

    @EnvironmentObject private var followService: FollowService
    @State private var users: [User] = []
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if users.isEmpty {
                Text(mode.emptyText)
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(users, id: \.id) { user in
                    NavigationLink {
                        UserProfileDetailView(
                            userId: user.id,
                            fallbackName: user.name,
                            fallbackProfilePic: user.profilePictureURL
                        )
                    } label: {
                        HStack(spacing: 12) {
                            personAvatar(user)
                                .frame(width: 40, height: 40)
                                .clipShape(SwiftUI.Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(user.name.isEmpty ? "User" : user.name)
                                    .font(.manrope(.body, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                if let username = user.username, !username.isEmpty {
                                    Text(AuthorHandle.format(username))
                                        .font(.manrope(.caption))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Theme.background)
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder
    private func personAvatar(_ user: User) -> some View {
        if let pic = user.profilePictureURL, !pic.isEmpty, let url = URL(string: pic) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                avatarPlaceholder
            }
        } else {
            avatarPlaceholder
        }
    }

    private var avatarPlaceholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 16))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        switch mode {
        case .followers:
            users = await followService.fetchFollowers(of: userId)
        case .following:
            users = await followService.fetchFollowing(of: userId)
        }
    }
}
