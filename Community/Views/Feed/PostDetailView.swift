//
//  PostDetailView.swift
//  Helpdecks
//
//  Facebook-style post + comments: clean comment list, sticky pill composer,
//  keyboard opens when you land on the screen.
//

import SwiftUI
import FirebaseAuth
import HelpDeskFonts

struct PostDetailView: View {
    let post: Post
    @EnvironmentObject private var authViewModel: AuthViewModel
    @EnvironmentObject private var moderationService: ModerationService
    @EnvironmentObject private var savedPostsService: SavedPostsService
    @EnvironmentObject private var messageRequestService: MessageRequestService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.hideMainTabBar) private var hideMainTabBar

    @FocusState private var isComposerFocused: Bool
    @State private var comments: [Comment] = []
    @State private var newCommentText = ""
    @State private var isLoading = false
    @State private var isSending = false
    @State private var commentError: String?
    @State private var fullscreenImages: [String] = []
    @State private var fullscreenStartIndex = 0
    @State private var showFullscreenImages = false
    @State private var likes: [String] = []
    @State private var boosts: [String] = []
    @State private var didSeedCounts = false
    @State private var isTogglingLike = false
    @State private var isTogglingBoost = false
    @State private var showOfferConfirm = false
    @State private var offerSubmitted = false
    @State private var chatTarget: MessageRequestService.DirectChatTarget?
    @State private var showChat = false
    @State private var isOpeningChat = false
    @State private var messageError: String?

    private let postService = PostService()
    private let teal = Constants.UI.helpCardTeal

    private var visibleComments: [Comment] {
        comments.filter { !moderationService.shouldHide(.comment, id: $0.id, authorId: $0.authorId) }
    }

    private var combinedPostText: String {
        [post.title, post.body]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    private var currentUserId: String { Auth.auth().currentUser?.uid ?? "" }
    private var isOwnPost: Bool { !currentUserId.isEmpty && currentUserId == post.authorId }
    private var isAskPost: Bool { (HelpPostKind(rawValue: post.helpKind) ?? .get) == .get }
    private var isLiked: Bool { likes.contains(currentUserId) }
    private var isBoosted: Bool { boosts.contains(currentUserId) }
    private var isSaved: Bool { savedPostsService.isSaved(post.id) }

    private let ink = Theme.textPrimary
    private let actionInk = Theme.textSecondary
    private let heartPink = Color(red: 240 / 255, green: 80 / 255, blue: 110 / 255)
    private let boostBlue = Color(red: 110 / 255, green: 155 / 255, blue: 255 / 255)
    private let offerGreen = Color(red: 23 / 255, green: 138 / 255, blue: 71 / 255)

    private var canSend: Bool {
        !newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSending
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    postHeader
                        .padding(.horizontal, 14)
                        .padding(.top, 10)
                        .padding(.bottom, 8)

                    if !combinedPostText.isEmpty {
                        Text(ContentFilter.masked(combinedPostText))
                            .font(.manrope(.body))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 10)
                    }

                    if !post.allImageURLs.isEmpty {
                        detailImagesGallery(urls: post.allImageURLs)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 8)
                    }

                    actionRow
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)

                    Rectangle().fill(Theme.hairline).frame(height: 1)
                        .padding(.bottom, 14)

                    commentsList
                        .padding(.bottom, 16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background)

            Divider()
            composerBar
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .navigationDestination(isPresented: $showChat) {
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
        }
        .alert(
            "Couldn’t open chat",
            isPresented: Binding(get: { messageError != nil }, set: { if !$0 { messageError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageError ?? "")
        }
        .confirmationDialog(
            "Send an offer?",
            isPresented: $showOfferConfirm,
            titleVisibility: .visible
        ) {
            Button("Send Offer") { Task { await sendOffer() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They’ll get it in their inbox and can reach out if they’re interested.")
        }
        .task {
            if !didSeedCounts {
                likes = post.likes
                boosts = post.boosts
                didSeedCounts = true
            }
            await loadComments()
        }
        .onAppear { hideMainTabBar.wrappedValue = true }
        .onDisappear { hideMainTabBar.wrappedValue = false }
        .onChange(of: moderationService.shouldHide(.post, id: post.id, authorId: post.authorId)) { _, hidden in
            if hidden { dismiss() }
        }
    }

    // MARK: - Images

    @ViewBuilder
    private func detailImagesGallery(urls: [String]) -> some View {
        Group {
            if urls.count == 1, let only = urls.first {
                detailImage(urlString: only, height: 360)
                    .onTapGesture { openFullscreen(urls: urls, start: 0) }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(urls.enumerated()), id: \.offset) { index, url in
                            detailImage(urlString: url, height: 320)
                                .frame(width: 280)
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
    private func detailImage(urlString: String, height: CGFloat) -> some View {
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

    // MARK: - Post header

    private var postHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            avatar(url: post.authorProfilePic, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(post.authorHandle)
                        .font(.manrope(.subheadline, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let linked = post.effectiveLinkedCircles.first(where: { !$0.id.isEmpty || !$0.name.isEmpty }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.tertiary)
                        linkedGroupBadge(linked)
                    }

                    helpKindBadge
                }

                Text(post.timestamp.timeAgoForPost())
                    .font(.manrope(.caption))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            ModerationMenuButton(
                target: ModerationTarget(
                    contentType: .post,
                    contentId: post.id,
                    authorId: post.authorId,
                    authorName: post.authorHandle,
                    contentText: combinedPostText
                )
            )
        }
    }

    // MARK: - Top bar (Threads-style)

    private var topBar: some View {
        ZStack {
            Text("Help card")
                .font(.manrope(.headline, weight: .bold))
                .foregroundStyle(ink)

            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plainTap)
                .accessibilityLabel("Back")
                Spacer()
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 48)
        .background(Theme.background)
    }

    // MARK: - Actions (heart · comment · boost · offer … save)

    private var actionRow: some View {
        HStack(spacing: 18) {
            Button {
                Task { await toggleLike() }
            } label: {
                actionLabel(asset: isLiked ? "IconHeartFill" : "IconHeart", count: likes.count, tint: isLiked ? heartPink : actionInk)
            }
            .buttonStyle(.plainTap)
            .disabled(isTogglingLike || currentUserId.isEmpty)
            .accessibilityLabel(isLiked ? "Unlike" : "Like")

            Button {
                isComposerFocused = true
            } label: {
                actionLabel(systemImage: "bubble.right", count: visibleComments.count, tint: actionInk)
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Comment")

            if isAskPost {
                Button {
                    Task { await toggleBoost() }
                } label: {
                    actionLabel(
                        systemImage: isBoosted ? "arrowshape.up.fill" : "arrowshape.up",
                        count: boosts.count,
                        tint: isBoosted ? boostBlue : actionInk
                    )
                }
                .buttonStyle(.plainTap)
                .disabled(isTogglingBoost || currentUserId.isEmpty)
                .accessibilityLabel(isBoosted ? "Remove boost" : "Boost post")

                if !isOwnPost {
                    // Message replaces Offer: opens a chat with the poster straight away.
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
                        .frame(width: 21, height: 21)
                        .foregroundStyle(actionInk)
                        .frame(height: 32)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plainTap)
                    .disabled(isOpeningChat)
                    .accessibilityLabel("Message the poster")
                }
            }

            Spacer(minLength: 0)

            ShareLink(
                item: Constants.shareURL(postId: post.id),
                subject: Text(post.title.isEmpty ? String(post.body.prefix(80)) : post.title),
                message: Text("\(post.title.isEmpty ? String(post.body.prefix(80)) : post.title) — on HelpDesk")
            ) {
                Image("IconShare")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 21, height: 21)
                    .foregroundStyle(actionInk)
                    .frame(width: 34, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Share post")

            Button {
                Task { await savedPostsService.toggleSave(postId: post.id) }
            } label: {
                Image(isSaved ? "IconBookmarkFill" : "IconBookmark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 21, height: 21)
                    .foregroundStyle(isSaved ? ink : actionInk)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel(isSaved ? "Remove from Saved" : "Save post")
        }
    }

    private func actionLabel(asset: String? = nil, systemImage: String? = nil, count: Int, tint: Color) -> some View {
        HStack(spacing: 5) {
            if let asset {
                Image(asset)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 19, weight: .regular))
            }
            if count > 0 {
                Text("\(count)")
                    .font(.manrope(.subheadline, weight: .medium))
            }
        }
        .foregroundStyle(tint)
        .frame(height: 32)
        .contentShape(Rectangle())
    }

    private var helpKindBadge: some View {
        let kind = HelpPostKind(rawValue: post.helpKind) ?? .get
        return HStack(spacing: 3) {
            Image(systemName: kind.iconSystemName)
                .font(.system(size: 9, weight: .bold))
            Text(kind.displayLabel)
                .font(.manropeScaled(baseSize: 11, relativeTo: .caption2, weight: .bold))
                .lineLimit(1)
        }
        .foregroundStyle(kind.badgeForegroundColor)
        .padding(.leading, 6)
        .padding(.trailing, 7)
        .padding(.vertical, 3)
        .background(kind.badgeBackgroundColor)
        .clipShape(Capsule())
        .fixedSize()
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
            .background(teal.opacity(0.12))
            .clipShape(Capsule())
            .lineLimit(1)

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

    // MARK: - Comments

    @ViewBuilder
    private var commentsList: some View {
        if isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else if visibleComments.isEmpty {
            Text("No comments yet. Be the first to comment.")
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
        } else {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(visibleComments, id: \.id) { comment in
                    CommentRow(comment: comment)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    // MARK: - Composer

    private var composerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let commentError {
                Text(commentError)
                    .font(.manrope(.caption))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 14)
            }

            HStack(alignment: .center, spacing: 10) {
                avatar(url: authViewModel.authService.currentUser?.profilePictureURL, size: 34)

                HStack(spacing: 8) {
                    TextField("Write a comment…", text: $newCommentText, axis: .vertical)
                        .font(.manrope(.body))
                        .lineLimit(1...4)
                        .focused($isComposerFocused)
                        .submitLabel(.send)
                        .onSubmit { Task { await submitComment() } }

                    Button {
                        Task { await submitComment() }
                    } label: {
                        if isSending {
                            ProgressView()
                                .frame(width: 22, height: 22)
                        } else {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(canSend ? teal : Color(.systemGray3))
                        }
                    }
                    .buttonStyle(.plainTap)
                    .disabled(!canSend)
                    .accessibilityLabel("Send comment")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.surfaceRaised)
                .clipShape(Capsule(style: .continuous))
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .background(Theme.background)
    }

    // MARK: - Shared bits

    @ViewBuilder
    private func avatar(url: String?, size: CGFloat) -> some View {
        Group {
            if let url, !url.isEmpty, let parsed = URL(string: url) {
                AsyncImage(url: parsed) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        avatarPlaceholder(size: size)
                    }
                }
            } else {
                avatarPlaceholder(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(SwiftUI.Circle())
    }

    private func avatarPlaceholder(size: CGFloat) -> some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: size * 0.4))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    private func loadComments() async {
        isLoading = true
        do {
            comments = try await postService.fetchComments(postId: post.id)
        } catch {
            #if DEBUG
            print("[PostDetailView] loadComments error: \(error)")
            #endif
        }
        isLoading = false
    }

    private func toggleLike() async {
        guard !currentUserId.isEmpty, !isTogglingLike else { return }
        isTogglingLike = true
        let was = isLiked
        if was { likes.removeAll { $0 == currentUserId } } else { likes.append(currentUserId) }
        do {
            try await postService.toggleLike(postId: post.id)
        } catch {
            if was { likes.append(currentUserId) } else { likes.removeAll { $0 == currentUserId } }
        }
        isTogglingLike = false
    }

    private func toggleBoost() async {
        guard !currentUserId.isEmpty, !isTogglingBoost, isAskPost else { return }
        isTogglingBoost = true
        let was = isBoosted
        if was { boosts.removeAll { $0 == currentUserId } } else { boosts.append(currentUserId) }
        do {
            try await postService.toggleBoost(postId: post.id)
        } catch {
            if was { boosts.append(currentUserId) } else { boosts.removeAll { $0 == currentUserId } }
        }
        isTogglingBoost = false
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

    private func sendOffer() async {
        guard !isOwnPost, !offerSubmitted else { return }
        do {
            try await messageRequestService.submitOfferToHelp(post: post)
            offerSubmitted = true
        } catch {
            commentError = error.localizedDescription
        }
    }

    private func submitComment() async {
        let text = newCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }
        commentError = nil
        isSending = true
        do {
            let comment = try await postService.addComment(postId: post.id, text: text)
            comments.append(comment)
            newCommentText = ""
            isComposerFocused = true
        } catch {
            commentError = (error as? ContentFilterError)?.errorDescription ?? error.localizedDescription
            #if DEBUG
            print("[PostDetailView] submitComment error: \(error)")
            #endif
        }
        isSending = false
    }
}

struct CommentRow: View {
    let comment: Comment

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            avatar

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(comment.authorName)
                        .font(.manrope(.subheadline, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(comment.timestamp.timeAgoForPost())
                        .font(.manrope(.caption))
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 0)

                    ModerationMenuButton(
                        target: ModerationTarget(
                            contentType: .comment,
                            contentId: comment.id,
                            authorId: comment.authorId,
                            authorName: comment.authorName,
                            contentText: comment.text,
                            parentId: comment.postId
                        )
                    ) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 22)
                            .contentShape(Rectangle())
                            .accessibilityLabel("More options")
                    }
                }

                Text(ContentFilter.masked(comment.text))
                    .font(.manrope(.body))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var avatar: some View {
        Group {
            if let pic = comment.authorProfilePic, !pic.isEmpty, let url = URL(string: pic) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: 36, height: 36)
        .clipShape(SwiftUI.Circle())
    }

    private var placeholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color(.systemGray2))
        }
    }
}
