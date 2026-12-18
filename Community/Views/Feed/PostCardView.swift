//
//  PostCardView.swift
//  Helpdecks
//
//  Threads-style compact feed post: avatar | handle · time, body, icon actions.
//

import SwiftUI
import FirebaseAuth
import HelpDeskFonts

struct PostCardView: View {
    let post: Post
    var onOfferHelp: () -> Void = {}
    var onDeleted: (() -> Void)? = nil

    @EnvironmentObject private var savedPostsService: SavedPostsService
    @EnvironmentObject private var moderationService: ModerationService
    @EnvironmentObject private var messageRequestService: MessageRequestService
    @Environment(\.hideMainTabBar) private var hideMainTabBar

    @StateObject private var postService = PostService()
    @StateObject private var circleService = CircleService()
    @State private var offerSubmitted = false
    /// Tapping anywhere on the card (outside its buttons) opens the Help card.
    @State private var showDetail = false
    /// Message button → direct chat with the poster.
    @State private var chatTarget: MessageRequestService.DirectChatTarget?
    @State private var showChat = false
    @State private var isOpeningChat = false
    @State private var messageError: String?
    @State private var showOfferConfirm = false
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var isExpanded = false
    @State private var likes: [String] = []
    @State private var boosts: [String] = []
    @State private var commentCount: Int = 0
    @State private var isTogglingLike = false
    @State private var isTogglingBoost = false
    @State private var showManageGroups = false
    @State private var manageGroups: [PostableGroup] = []
    @State private var manageSelectedIds: Set<String> = []
    @State private var isLoadingManageGroups = false
    @State private var isSavingGroups = false
    @State private var manageError: String?
    @State private var fullscreenImages: [String] = []
    @State private var fullscreenStartIndex = 0
    @State private var showFullscreenImages = false

    private let teal = Constants.UI.helpCardTeal
    private let collapsedLineLimit = 5

    private var currentUserId: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var isOwnPost: Bool {
        currentUserId == post.authorId
    }

    private var isSaved: Bool {
        savedPostsService.isSaved(post.id)
    }

    private var isLiked: Bool {
        likes.contains(currentUserId)
    }

    private var isBoosted: Bool {
        boosts.contains(currentUserId)
    }

    private var resolvedHelpKind: HelpPostKind {
        HelpPostKind(rawValue: post.helpKind) ?? .get
    }

    private var isAskPost: Bool {
        resolvedHelpKind == .get
    }

    private var combinedText: String {
        [post.title, post.body]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    private var maskedText: String {
        ContentFilter.masked(combinedText)
    }

    private var needsSeeMore: Bool {
        let lines = maskedText.components(separatedBy: .newlines).count
        return maskedText.count > 180 || lines > collapsedLineLimit
    }

    var body: some View {
        if !moderationService.shouldHide(.post, id: post.id, authorId: post.authorId) {
            postContent
                .onAppear {
                    likes = post.likes
                    boosts = post.boosts
                    commentCount = post.commentCount
                }
                .onChange(of: post.likes) { _, new in likes = new }
                .onChange(of: post.boosts) { _, new in boosts = new }
                .onChange(of: post.commentCount) { _, new in commentCount = new }
        }
    }

    private var moderationTarget: ModerationTarget {
        ModerationTarget(
            contentType: .post,
            contentId: post.id,
            authorId: post.authorId,
            authorName: post.authorHandle,
            contentText: combinedText
        )
    }

    private var postContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                authorAvatarLink

                VStack(alignment: .leading, spacing: 6) {
                    headerLine
                    if !maskedText.isEmpty {
                        expandableBody
                    }
                    if !post.allImageURLs.isEmpty {
                        postImagesGallery(urls: post.allImageURLs)
                            .padding(.top, 2)
                    }
                    actionRow
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 12)
            // Whole card is tappable; buttons, links and images inside still win.
            .contentShape(Rectangle())
            .onTapGesture { showDetail = true }

            Divider()
                .overlay(Theme.hairline)
        }
        .background(Theme.background)
        .background(
            // A link (not navigationDestination) so it works inside LazyVStack feeds.
            NavigationLink(destination: PostDetailView(post: post), isActive: $showDetail) { EmptyView() }
                .hidden()
        )
        .background(
            NavigationLink(isActive: $showChat) {
                if let chatTarget {
                    DirectChatView(
                        chatId: chatTarget.chatId,
                        otherUserId: chatTarget.otherUserId,
                        otherUserName: chatTarget.otherUserName,
                        linkedPostId: chatTarget.postId,
                        linkedPostTitle: chatTarget.postTitle,
                        sourceType: "post",
                        hideMainTabBar: hideMainTabBar
                    )
                }
            } label: { EmptyView() }
            .hidden()
        )
        .onChange(of: showChat) { _, open in
            // Back from the chat to the feed: bring the tab bar back.
            if !open { hideMainTabBar.wrappedValue = false }
        }
        .alert(
            "Couldn’t open chat",
            isPresented: Binding(get: { messageError != nil }, set: { if !$0 { messageError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageError ?? "")
        }
        .sheet(isPresented: $showOfferConfirm) { offerConfirmSheet }
        .fullScreenCover(isPresented: $showManageGroups) {
            SelectGroupsView(
                groups: manageGroups,
                isLoading: isLoadingManageGroups,
                selectedIds: $manageSelectedIds,
                maxGroups: 1,
                accent: teal,
                title: "Link group",
                subtitle: "Your post stays on your profile and also shows in the group you link.",
                onDone: { ids in Task { await saveLinkedGroups(ids) } }
            )
        }
        .alert(
            "Couldn’t update groups",
            isPresented: Binding(get: { manageError != nil }, set: { if !$0 { manageError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(manageError ?? "")
        }
        .confirmationDialog(
            "Delete this post?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { Task { await deleteOwnPost() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                post.siblingPostIds.isEmpty
                    ? "This removes the post from HelpDesk for everyone."
                    : "This removes the post from all groups it was shared to."
            )
        }
        .alert(
            "Couldn’t delete",
            isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    // MARK: - Header

    private var headerLine: some View {
        HStack(alignment: .center, spacing: 6) {
            Group {
                if post.authorId.isEmpty {
                    handleLabel
                } else {
                    NavigationLink {
                        UserProfileDetailView(
                            userId: post.authorId,
                            fallbackName: post.authorName,
                            fallbackProfilePic: post.authorProfilePic
                        )
                    } label: {
                        handleLabel
                    }
                    .buttonStyle(.plainTap)
                }
            }

            if let linked = post.effectiveLinkedCircles.first(where: { !$0.id.isEmpty || !$0.name.isEmpty }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
                linkedGroupBadge(linked)
            }

            Text("·")
                .font(.manrope(.caption))
                .foregroundStyle(.tertiary)

            Text(post.timestamp.timeAgoForPost())
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()

            HStack(spacing: 3) {
                Image(systemName: resolvedHelpKind.iconSystemName)
                    .font(.system(size: 9, weight: .bold))
                Text(resolvedHelpKind.displayLabel)
                    .font(.manropeScaled(baseSize: 11, relativeTo: .caption2, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(resolvedHelpKind.badgeForegroundColor)
            .padding(.leading, 6)
            .padding(.trailing, 7)
            .padding(.vertical, 3)
            .background(resolvedHelpKind.badgeBackgroundColor)
            .clipShape(Capsule())
            .fixedSize()
            .layoutPriority(2)

            Spacer(minLength: 4)

            if isOwnPost {
                ownPostMenu
            } else {
                othersPostMenu
            }
        }
    }

    private var handleLabel: some View {
        Text(post.authorHandle)
            .font(.manrope(.subheadline, weight: .bold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .layoutPriority(1)
    }

    @ViewBuilder
    private var authorAvatarLink: some View {
        let avatar = avatarView
        if post.authorId.isEmpty {
            avatar
        } else {
            NavigationLink {
                UserProfileDetailView(
                    userId: post.authorId,
                    fallbackName: post.authorName,
                    fallbackProfilePic: post.authorProfilePic
                )
            } label: {
                avatar
            }
            .buttonStyle(.plainTap)
        }
    }

    private var ownPostMenu: some View {
        Menu {
            savePostMenuButton
            if !post.isLegacyMergedCopy {
                Button {
                    openManageGroups()
                } label: {
                    Label("Link group", systemImage: "person.3")
                }
                .disabled(isSavingGroups)
            }
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("Delete Post", systemImage: "trash")
            }
        } label: {
            Group {
                if isDeleting || isSavingGroups {
                    ProgressView().frame(width: 28, height: 28)
                } else {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }
            }
        }
        .disabled(isDeleting || isSavingGroups)
    }

    private var othersPostMenu: some View {
        ModerationMenuButton(target: moderationTarget) {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
    }

    private var savePostMenuButton: some View {
        Button {
            Task { await savedPostsService.toggleSave(postId: post.id) }
        } label: {
            Label(
                isSaved ? "Remove from Saved" : "Save Post",
                systemImage: isSaved ? "bookmark.fill" : "bookmark"
            )
        }
    }

    // MARK: - Manage Groups

    private func openManageGroups() {
        manageSelectedIds = Set(post.effectiveLinkedCircles.map(\.id).filter { !$0.isEmpty })
        showManageGroups = true
        Task { await loadManageGroups() }
    }

    private func loadManageGroups() async {
        isLoadingManageGroups = true
        var merged: [PostableGroup] = []
        do {
            let interest = try await circleService.fetchInterestGroups()
            let location = try await circleService.fetchLocationGroups(popularOnly: false)
            for circle in interest + location {
                merged.append(PostableGroup(id: circle.id, name: circle.name, country: circle.country))
            }
            let remote = try await circleService.fetchPublicCircles()
            let existing = Set(merged.map { $0.name.lowercased() })
            for circle in remote where !existing.contains(circle.name.lowercased()) {
                merged.append(PostableGroup(id: circle.id, name: circle.name, country: circle.country))
            }
        } catch {
            #if DEBUG
            print("[PostCardView] loadManageGroups: \(error)")
            #endif
        }
        merged.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        manageGroups = merged
        for linked in post.effectiveLinkedCircles {
            guard !manageSelectedIds.contains(linked.id) else { continue }
            if let match = merged.first(where: { $0.name.caseInsensitiveCompare(linked.name) == .orderedSame }) {
                manageSelectedIds.insert(match.id)
            }
        }
        isLoadingManageGroups = false
    }

    private func saveLinkedGroups(_ ids: Set<String>) async {
        let existing = post.effectiveLinkedCircles
        let linked: [LinkedCircle] = ids.compactMap { id in
            if let group = manageGroups.first(where: { $0.id == id }) {
                return LinkedCircle(id: group.id, name: group.name)
            }
            if let prior = existing.first(where: { $0.id == id }) {
                return prior
            }
            return nil
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        isSavingGroups = true
        do {
            try await postService.updateLinkedGroups(post: post, linkedCircles: linked)
        } catch {
            manageError = error.localizedDescription
        }
        isSavingGroups = false
    }

    // MARK: - Body

    private var expandableBody: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(maskedText)
                .font(.manrope(.subheadline))
                .foregroundStyle(.primary)
                .lineLimit(isExpanded || !needsSeeMore ? nil : collapsedLineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            if needsSeeMore {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { isExpanded.toggle() }
                } label: {
                    Text(isExpanded ? "See less" : "See more")
                        .font(.manrope(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plainTap)
            }
        }
    }

    @ViewBuilder
    private func linkedGroupBadge(_ linked: LinkedCircle) -> some View {
        let label = linked.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = label.isEmpty ? "Group" : label
        let badge = Text(title)
            .font(.manrope(.caption2, weight: .semibold))
            .foregroundStyle(teal)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .lineLimit(1)
            .truncationMode(.tail)
            .background(teal.opacity(0.12))
            .clipShape(Capsule())

        if linked.id.isEmpty {
            badge
        } else {
            NavigationLink {
                CircleFeedLinkDestination(linked: linked)
            } label: {
                badge
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Open \(title) group")
        }
    }

    @ViewBuilder
    private func postImagesGallery(urls: [String]) -> some View {
        Group {
            if urls.count == 1, let only = urls.first {
                postImage(urlString: only, height: 320)
                    .onTapGesture { openFullscreen(urls: urls, start: 0) }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(urls.enumerated()), id: \.offset) { index, url in
                            postImage(urlString: url, height: 280)
                                .frame(width: 260)
                                .onTapGesture { openFullscreen(urls: urls, start: index) }
                        }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showFullscreenImages) {
            FullscreenImageViewer(urls: fullscreenImages, startIndex: fullscreenStartIndex)
        }
    }

    private func openFullscreen(urls: [String], start: Int) {
        fullscreenImages = urls
        fullscreenStartIndex = start
        showFullscreenImages = true
    }

    @ViewBuilder
    private func postImage(urlString: String, height: CGFloat) -> some View {
        AsyncImage(url: URL(string: urlString)) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .clipped()
            case .failure:
                Color(.systemGray5)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
            case .empty:
                Color(.systemGray5)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .overlay { ProgressView() }
            @unknown default:
                Color(.systemGray5)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Actions

    private let actionInk = Theme.textSecondary
    /// Boost uses blue so it never matches the amber Ask tag or the green Offer.
    private let boostActiveInk = Color(red: 29 / 255, green: 78 / 255, blue: 216 / 255)
    private let offerGreen = Color(red: 23 / 255, green: 138 / 255, blue: 71 / 255)

    private var actionRow: some View {
        HStack(spacing: 2) {
            Button {
                Task { await toggleLike() }
            } label: {
                metricLabel(
                    systemImage: isLiked ? "IconHeartFill" : "IconHeart",
                    count: likes.count,
                    tint: isLiked ? Color(red: 240 / 255, green: 80 / 255, blue: 110 / 255) : actionInk
                )
            }
            .buttonStyle(.plainTap)
            .disabled(isTogglingLike || currentUserId.isEmpty)
            .accessibilityLabel("Like")
            .padding(.trailing, 14)

            Button {
                showDetail = true
            } label: {
                metricLabel(
                    systemImage: "bubble.right",
                    count: commentCount,
                    tint: actionInk
                )
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Comment")

            if isAskPost {
                boostButton
                    .padding(.leading, 16)
                if !isOwnPost {
                    messageButton
                        .padding(.leading, 18)
                }
            }

            Spacer(minLength: 0)

            shareButton
        }
        .padding(.top, 2)
    }

    /// Soft speech bubble: opens a chat with the poster straight away (replaces Offer).
    private var messageButton: some View {
        Button {
            Task { await openChat() }
        } label: {
            Group {
                if isOpeningChat {
                    ProgressView().controlSize(.small)
                } else {
                    Image("IconMessage")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                }
            }
            .frame(width: 20, height: 20)
            .foregroundStyle(actionInk)
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .disabled(isOpeningChat || currentUserId.isEmpty)
        .accessibilityLabel("Message \(post.authorHandle)")
    }

    /// Forward arrow: opens the phone's share sheet with the post's link.
    private var shareButton: some View {
        ShareLink(
            item: Constants.shareURL(postId: post.id),
            subject: Text(shareTitle),
            message: Text("\(shareTitle) — on HelpDesk")
        ) {
            Image("IconShare")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(actionInk)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel("Share post")
    }

    private var shareTitle: String {
        let t = post.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? String(post.body.prefix(80)) : t
    }

    private func openChat() async {
        guard !isOpeningChat else { return }
        isOpeningChat = true
        defer { isOpeningChat = false }
        do {
            chatTarget = try await messageRequestService.startDirectChat(post: post)
            showChat = true
        } catch {
            messageError = error.localizedDescription
        }
    }

    private var boostButton: some View {
        Button {
            Task { await toggleBoost() }
        } label: {
            metricLabel(
                systemImage: isBoosted ? "arrowshape.up.fill" : "arrowshape.up",
                count: boosts.count,
                tint: isBoosted ? boostActiveInk : actionInk
            )
            .frame(height: 32)
        }
        .buttonStyle(.plainTap)
        .disabled(isTogglingBoost || currentUserId.isEmpty)
        .accessibilityLabel(isBoosted ? "Remove boost" : "Boost post")
        .accessibilityAddTraits(isBoosted ? .isSelected : [])
    }

    private var offerButton: some View {
        Button {
            guard !isOwnPost, !offerSubmitted else { return }
            showOfferConfirm = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: offerSubmitted ? "checkmark" : "handshake")
                    .font(.system(size: 10, weight: .bold))
                Text(offerSubmitted ? "Sent" : "Offer")
                    .font(.manropeScaled(baseSize: 12, relativeTo: .caption, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.leading, 9)
            .padding(.trailing, 11)
            .frame(height: 28)
            .fixedSize()
            .background((isOwnPost || offerSubmitted) ? offerGreen.opacity(0.55) : offerGreen)
            .clipShape(Capsule())
        }
        .buttonStyle(.plainTap)
        .disabled(isOwnPost || offerSubmitted)
        .accessibilityLabel(offerSubmitted ? "Offer sent" : "Offer help")
    }

    private func metricLabel(systemImage: String, count: Int, tint: Color) -> some View {
        HStack(spacing: 4) {
            // Names starting with "Icon" are Helpdesk's own icons (Assets.xcassets); the rest are SF Symbols.
            if systemImage.hasPrefix("Icon") {
                Image(systemImage)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 19, height: 19)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .regular))
            }
            if count > 0 {
                Text("\(count)")
                    .font(.manrope(.caption, weight: .medium))
            }
        }
        .foregroundStyle(tint)
        .contentShape(Rectangle())
    }

    private var offerConfirmSheet: some View {
        VStack(spacing: 20) {
            Text("Send an offer? They’ll get it in their inbox and can reach out if they’re interested.")
                .font(.manrope(.body))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button {
                    showOfferConfirm = false
                } label: {
                    Text("Cancel")
                        .font(.manrope(.subheadline, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(.systemGray5))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plainTap)

                Button {
                    showOfferConfirm = false
                    onOfferHelp()
                    offerSubmitted = true
                } label: {
                    Text("Send Offer")
                        .font(.manrope(.subheadline, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(offerGreen)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plainTap)
            }
        }
        .padding(24)
        .presentationDetents([.height(240)])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private var avatarView: some View {
        Group {
            if let pic = post.authorProfilePic, !pic.isEmpty {
                AsyncImage(url: URL(string: pic)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "person.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 16, height: 16)
                        .foregroundColor(Color(.systemGray3))
                }
            } else {
                Image(systemName: "person.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
                    .foregroundColor(Color(.systemGray3))
            }
        }
        .frame(width: 36, height: 36)
        .background(Color(.systemGray5))
        .clipShape(SwiftUI.Circle())
    }

    private func toggleLike() async {
        guard !currentUserId.isEmpty, !isTogglingLike else { return }
        isTogglingLike = true
        let wasLiked = isLiked
        if wasLiked {
            likes.removeAll { $0 == currentUserId }
        } else {
            likes.append(currentUserId)
        }
        do {
            try await postService.toggleLike(postId: post.id)
            post.likes = likes
        } catch {
            if wasLiked {
                likes.append(currentUserId)
            } else {
                likes.removeAll { $0 == currentUserId }
            }
            #if DEBUG
            print("[PostCardView] toggleLike error: \(error)")
            #endif
        }
        isTogglingLike = false
    }

    private func toggleBoost() async {
        guard !currentUserId.isEmpty, !isTogglingBoost, isAskPost else { return }
        isTogglingBoost = true
        let wasBoosted = isBoosted
        if wasBoosted {
            boosts.removeAll { $0 == currentUserId }
        } else {
            boosts.append(currentUserId)
        }
        do {
            try await postService.toggleBoost(postId: post.id)
            post.boosts = boosts
        } catch {
            if wasBoosted {
                boosts.append(currentUserId)
            } else {
                boosts.removeAll { $0 == currentUserId }
            }
            #if DEBUG
            print("[PostCardView] toggleBoost error: \(error)")
            #endif
        }
        isTogglingBoost = false
    }

    private func deleteOwnPost() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await postService.deletePost(post)
            onDeleted?()
        } catch {
            deleteError = error.localizedDescription
        }
    }
}
