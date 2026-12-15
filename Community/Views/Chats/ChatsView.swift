//
//  ChatsView.swift
//  Helpdecks
//

import FirebaseAuth
import FirebaseFirestore
import SwiftUI
import HelpDeskFonts

private struct ChatThreadRoute: Hashable {
    let chatId: String
    let otherUserId: String
    let otherUserName: String
    var linkedPostId: String = ""
    var linkedPostTitle: String = ""
    var sourceType: String = "post"
}

struct ChatsView: View {
    @Binding var hideMainTabBar: Bool
    @Binding var selectedTab: Int
    @Binding var tabBarCollapsed: Bool
    @EnvironmentObject var messageRequestService: MessageRequestService
    @EnvironmentObject private var moderationService: ModerationService

    @State private var messageRequests: [MessageRequest] = []
    @State private var activeChatRoute: ChatThreadRoute?
    @State private var isLoading = true
    @State private var processingRequestId: String?
    @State private var deleteError: String?
    @State private var loadRequestsError: String?
    @State private var searchText = ""
    @State private var isSearching = false
    @State private var showWaitingOffers = false
    @FocusState private var searchFocused: Bool

    private let forestGreen = Constants.UI.feedNavTitleGreen

    private var currentUserId: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    /// Pending offers first, then active chats; hide denied and blocked users. Dedupes seeded duplicates.
    private var inboxItems: [MessageRequest] {
        let ranked = messageRequests
            .filter { $0.status != .denied }
            .filter { !moderationService.isBlocked($0.counterparty(for: currentUserId).id) }
            .sorted { lhs, rhs in
                func rank(_ status: MessageRequest.MessageRequestStatus) -> Int {
                    switch status {
                    case .pending: return 0
                    case .approved: return 1
                    case .denied: return 2
                    }
                }
                let left = rank(lhs.status)
                let right = rank(rhs.status)
                if left != right { return left < right }
                return lhs.createdAt > rhs.createdAt
            }

        var seenChats = Set<String>()
        var seenPendingKeys = Set<String>()
        var unique: [MessageRequest] = []
        for item in ranked {
            if item.status == .approved {
                let key = item.chatId ?? item.id
                if seenChats.contains(key) { continue }
                seenChats.insert(key)
            } else if item.status == .pending {
                let key = "\(item.requesterId)|\(item.recipientId)|\(item.postId)"
                if seenPendingKeys.contains(key) { continue }
                seenPendingKeys.insert(key)
            }
            unique.append(item)
        }
        return unique
    }

    private var waitingOutgoingItems: [MessageRequest] {
        inboxItems.filter { $0.status == .pending && $0.requesterId == currentUserId }
    }

    /// Chats and incoming help offers — not “Waiting for…” outgoing pings.
    private var primaryInboxItems: [MessageRequest] {
        inboxItems.filter { request in
            if request.status == .approved { return true }
            return request.status == .pending && request.recipientId == currentUserId
        }
    }

    private var visibleInboxItems: [MessageRequest] {
        showWaitingOffers ? waitingOutgoingItems : primaryInboxItems
    }

    private var filteredInboxItems: [MessageRequest] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return visibleInboxItems }
        return visibleInboxItems.filter { request in
            let party = request.counterparty(for: currentUserId)
            return party.name.lowercased().contains(query)
                || request.postTitle.lowercased().contains(query)
                || request.postCircleName.lowercased().contains(query)
                || request.requesterName.lowercased().contains(query)
                || request.recipientName.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                messagesHeader
                filterPills
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)

                Group {
                    if isLoading {
                        ProgressView()
                            .tint(forestGreen)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if inboxItems.isEmpty {
                        emptyState
                    } else if filteredInboxItems.isEmpty {
                        waitingEmptyCopy
                            .font(.manrope(.subheadline))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.horizontal, 32)
                    } else {
                        conversationList
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background.ignoresSafeArea().allowsHitTesting(false))
            .navigationBarHidden(true)
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await loadRequests() }
            .task { await loadRequests() }
            .onChange(of: messageRequestService.pendingIncomingRequestCount) { _, _ in
                Task { await loadRequests() }
            }
            .alert("Could not delete", isPresented: .init(
                get: { deleteError != nil },
                set: { if !$0 { deleteError = nil } }
            )) {
                Button("OK", role: .cancel) { deleteError = nil }
            } message: {
                Text(deleteError ?? "")
            }
            .navigationDestination(item: $activeChatRoute) { route in
                DirectChatView(
                    chatId: route.chatId,
                    otherUserId: route.otherUserId,
                    otherUserName: route.otherUserName,
                    linkedPostId: route.linkedPostId,
                    linkedPostTitle: route.linkedPostTitle,
                    sourceType: route.sourceType,
                    hideMainTabBar: $hideMainTabBar
                )
                .environmentObject(messageRequestService)
            }
            .onChange(of: activeChatRoute) { _, _ in
                syncTabBarVisibility()
            }
            .onChange(of: searchFocused) { _, focused in
                if focused { isSearching = true }
                syncTabBarVisibility()
            }
            .onAppear {
                syncTabBarVisibility()
            }
            .onDisappear {
                if activeChatRoute == nil, !isSearching {
                    hideMainTabBar = false
                }
            }
        }
    }

    private var messagesHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Messages")
                .font(.manrope(.largeTitle, weight: .bold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.top, 8)

            MessagesSearchBar(text: $searchText, isFocused: $searchFocused)
                .padding(.horizontal, 16)
        }
        .padding(.bottom, 8)
        .background {
            Theme.background.ignoresSafeArea(edges: .top)
        }
    }

    private var filterPills: some View {
        HStack(spacing: 8) {
            filterPill(
                title: "Inbox",
                selected: !showWaitingOffers,
                badge: primaryInboxItems.isEmpty ? nil : primaryInboxItems.count
            ) {
                withAnimation(.easeOut(duration: 0.12)) { showWaitingOffers = false }
            }
            filterPill(
                title: "Waiting",
                selected: showWaitingOffers,
                badge: waitingOutgoingItems.isEmpty ? nil : waitingOutgoingItems.count
            ) {
                withAnimation(.easeOut(duration: 0.12)) { showWaitingOffers = true }
            }
            Spacer(minLength: 0)
        }
    }

    private func filterPill(title: String, selected: Bool, badge: Int?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.manrope(.subheadline, weight: .semibold))
                if let badge {
                    Text("\(badge)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(selected ? Color.black : Theme.textPrimary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(selected ? Color.black.opacity(0.12) : Color.white.opacity(0.12))
                        .clipShape(Capsule())
                }
            }
            // Selected = white pill with black text (same as the Post button).
            .foregroundStyle(selected ? Color.black : Theme.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(selected ? Color.white : Theme.surfaceRaised)
            .clipShape(Capsule())
        }
        .buttonStyle(.plainTap)
    }

    private var conversationList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(filteredInboxItems) { request in
                    row(for: request)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .contextMenu {
                            Button(role: .destructive) {
                                Task { await deleteRequest(request) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    Divider().padding(.leading, 72)
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .hideTabBarOnScroll($tabBarCollapsed)
        .scrollDismissesKeyboard(.immediately)
    }

    private var waitingEmptyCopy: Text {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            return Text("No messages match “\(query)”")
        }
        if showWaitingOffers {
            return Text("No pending help offers. When you tap Help on a post, it shows up here until they accept.")
        }
        if !waitingOutgoingItems.isEmpty {
            return Text("No conversations yet. Turn on Waiting to see offers you’ve sent.")
        }
        return Text("No conversations yet")
    }

    @ViewBuilder
    private func row(for request: MessageRequest) -> some View {
        let party = request.counterparty(for: currentUserId)
        let isRecipient = currentUserId == request.recipientId

        if request.status == .approved, let chatId = request.chatId {
            Button {
                activeChatRoute = ChatThreadRoute(
                    chatId: chatId,
                    otherUserId: party.id,
                    otherUserName: party.name,
                    linkedPostId: request.postId,
                    linkedPostTitle: request.postTitle,
                    sourceType: request.sourceType
                )
            } label: {
                MessagesConversationRow(
                    displayName: party.name,
                    profilePic: party.profilePic,
                    postTitle: request.postTitle,
                    createdAt: request.createdAt
                )
            }
            .buttonStyle(.plainTap)
        } else if request.status == .pending, isRecipient {
            OfferToHelpRequestCard(
                request: request,
                isProcessing: processingRequestId == request.id,
                onAccept: { Task { await approveRequest(request) } },
                onDecline: { Task { await denyRequest(request) } }
            )
        } else if request.status == .pending {
            PendingOutgoingOfferRow(request: request)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 36)

            if let loadRequestsError {
                Text("Couldn’t load messages")
                    .font(.manrope(.title3, weight: .bold))
                Text(loadRequestsError)
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            } else {
                ZStack(alignment: .top) {
                    Image("LandingLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                        .padding(18)
                        .background(Theme.surfaceRaised)
                        .clipShape(SwiftUI.Circle())

                    Image(systemName: "ellipsis.bubble.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .padding(6)
                        .background(Theme.background)
                        .clipShape(SwiftUI.Circle())
                        .overlay(SwiftUI.Circle().strokeBorder(Color(.systemGray5), lineWidth: 1))
                        .offset(y: -10)
                }
                .padding(.top, 8)

                Text("Keep help conversations close")
                    .font(.manrope(.title3, weight: .bold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                Text("When someone offers help on a post—or you do—the chat shows up here. Accept an offer to start messaging.")
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.horizontal, 36)

                Button {
                    selectedTab = 0
                } label: {
                    Text("Browse the feed")
                        .font(.manrope(.subheadline, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plainTap)
                .padding(.top, 6)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func syncTabBarVisibility() {
        hideMainTabBar = activeChatRoute != nil || isSearching
    }

    private func exitSearch() {
        searchFocused = false
        isSearching = false
        syncTabBarVisibility()
    }

    private func loadRequests() async {
        loadRequestsError = nil
        guard !currentUserId.isEmpty else {
            messageRequests = []
            isLoading = false
            return
        }
        isLoading = true
        do {
            messageRequests = try await messageRequestService.fetchUserMessageRequests(userId: currentUserId)
        } catch {
            loadRequestsError = error.localizedDescription
            #if DEBUG
            print("[ChatsView] loadRequests error: \(error)")
            #endif
        }
        isLoading = false
    }

    private func approveRequest(_ request: MessageRequest) async {
        guard request.status == .pending else { return }
        processingRequestId = request.id
        defer { processingRequestId = nil }
        do {
            try await messageRequestService.approveRequest(request)
            await loadRequests()
        } catch {
            #if DEBUG
            print("[ChatsView] approve error: \(error)")
            #endif
        }
    }

    private func denyRequest(_ request: MessageRequest) async {
        guard request.status == .pending else { return }
        processingRequestId = request.id
        defer { processingRequestId = nil }
        do {
            try await messageRequestService.denyRequest(request)
            await loadRequests()
        } catch {
            #if DEBUG
            print("[ChatsView] deny error: \(error)")
            #endif
        }
    }

    private func deleteRequest(_ request: MessageRequest) async {
        do {
            try await messageRequestService.deleteRequest(request)
            await loadRequests()
        } catch {
            deleteError = error.localizedDescription
        }
    }
}

// MARK: - Conversation row

private struct MessagesConversationRow: View {
    let displayName: String
    let profilePic: String?
    let postTitle: String
    let createdAt: Date

    private let forestGreen = Constants.UI.feedNavTitleGreen
    private let creamRowBackground = Theme.background

    private var preview: String {
        let title = postTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty { return "Tap to continue the conversation" }
        return "Re: \(title)"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            avatar

            VStack(alignment: .leading, spacing: 5) {
                Text(displayName)
                    .font(.manrope(.subheadline, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(preview)
                    .font(.manrope(.caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(createdAt.compactChatTime())
                .font(.manrope(.caption2, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color(.systemGray5), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
    }

    @ViewBuilder
    private var avatar: some View {
        if let pic = profilePic, !pic.isEmpty {
            AsyncImage(url: URL(string: pic)) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFill()
                default:
                    avatarPlaceholder
                }
            }
            .frame(width: 50, height: 50)
            .clipShape(SwiftUI.Circle())
        } else {
            avatarPlaceholder
                .frame(width: 50, height: 50)
                .clipShape(SwiftUI.Circle())
        }
    }

    private var avatarPlaceholder: some View {
        ZStack {
            creamRowBackground
            Text(initials)
                .font(.manrope(.caption, weight: .bold))
                .foregroundStyle(Constants.UI.helpCardTeal)
        }
    }

    private var initials: String {
        let parts = displayName.split(separator: " ")
        return String(parts.prefix(2).compactMap(\.first)).uppercased()
    }
}

// MARK: - Pending incoming offer

private struct OfferToHelpRequestCard: View {
    let request: MessageRequest
    var isProcessing: Bool
    let onAccept: () -> Void
    let onDecline: () -> Void

    private let forestGreen = Constants.UI.feedNavTitleGreen

    private var headline: String {
        let name = request.requesterName
        let title = request.postTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty {
            return "\(name) offered to help with your post"
        }
        let short = title.count > 52 ? String(title.prefix(49)) + "…" : title
        return "\(name) offered to help with “\(short)”"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            requesterAvatar

            VStack(alignment: .leading, spacing: 12) {
                Text(headline)
                    .font(.manrope(.subheadline, weight: .bold))
                    .foregroundStyle(forestGreen)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Text(request.createdAt.compactChatTime())
                    if !request.postCircleName.isEmpty {
                        Text("•")
                        Text(request.postCircleName)
                    }
                }
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button(action: onDecline) {
                        Text("Decline")
                            .font(.manrope(.subheadline, weight: .semibold))
                            .foregroundStyle(forestGreen)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Theme.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().strokeBorder(Color(.systemGray4), lineWidth: 1))
                    }
                    .buttonStyle(.plainTap)
                    .disabled(isProcessing)

                    Button(action: onAccept) {
                        Group {
                            if isProcessing {
                                ProgressView().tint(.white)
                            } else {
                                Text("Accept & chat")
                                    .font(.manrope(.subheadline, weight: .bold))
                            }
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(forestGreen)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plainTap)
                    .disabled(isProcessing)
                }
            }
        }
        .padding(18)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
    }

    @ViewBuilder
    private var requesterAvatar: some View {
        if let pic = request.requesterProfilePic, !pic.isEmpty {
            AsyncImage(url: URL(string: pic)) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFill()
                default:
                    avatarPlaceholder
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(SwiftUI.Circle())
        } else {
            avatarPlaceholder
                .frame(width: 52, height: 52)
                .clipShape(SwiftUI.Circle())
        }
    }

    private var avatarPlaceholder: some View {
        ZStack {
            Theme.greenTint
            Image(systemName: "person.fill")
                .font(.system(size: 22))
                .foregroundStyle(Constants.UI.helpCardTeal)
        }
    }
}

// MARK: - Pending outgoing offer (helper waiting)

private struct PendingOutgoingOfferRow: View {
    let request: MessageRequest

    private let forestGreen = Constants.UI.feedNavTitleGreen

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "clock.fill")
                .font(.system(size: 20))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .background(Theme.surfaceRaised)
                .clipShape(SwiftUI.Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("Waiting for \(request.recipientName)")
                    .font(.manrope(.subheadline, weight: .semibold))
                    .foregroundStyle(forestGreen)
                Text("You offered to help with “\(request.postTitle)”")
                    .font(.manrope(.caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color(.systemGray5), lineWidth: 1)
        )
    }
}

// MARK: - Search

private struct MessagesSearchBar: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color(.systemGray))

            TextField("Search messages", text: $text)
                .font(.manrope(.body))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused(isFocused)
                .submitLabel(.done)
                .onSubmit { isFocused.wrappedValue = false }

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color(.systemGray3))
                }
                .buttonStyle(.plainTap)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }
}

// MARK: - Direct chat thread

struct DirectChatView: View {
    let chatId: String
    let otherUserId: String
    let otherUserName: String
    var linkedPostId: String = ""
    var linkedPostTitle: String = ""
    var sourceType: String = "post"
    @Binding var hideMainTabBar: Bool

    @EnvironmentObject private var messageRequestService: MessageRequestService
    @EnvironmentObject private var moderationService: ModerationService
    @Environment(\.dismiss) private var dismiss
    @FocusState private var composerFocused: Bool
    @State private var messageToReport: StoredChatMessage?
    @State private var reportConfirmation: String?
    @State private var draftText = ""
    @State private var messages: [StoredChatMessage] = []
    @State private var isSending = false
    @State private var isDemoReplying = false
    @State private var loadError: String?
    @State private var chatListener: ListenerRegistration?
    @State private var linkedItems: [ChatLinkedItem] = []

    private var shouldSimulateReply: Bool {
        let name = otherUserName.lowercased()
        return name.contains("demo helper") || name.contains("app reviewer")
    }

    private let demoReplies = [
        "Got it — I’ll follow up shortly.",
        "Sounds good. I’m around if you need anything else.",
        "Thanks for the update!",
    ]

    private var currentUserId: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var visibleMessages: [StoredChatMessage] {
        messages.filter { msg in
            msg.isFromCurrentUser(currentUserId)
                || !moderationService.shouldHide(.message, id: msg.id, authorId: otherUserId)
        }
    }

    private var timelineEntries: [ChatTimelineEntry] {
        var entries: [ChatTimelineEntry] = linkedItems.map { .linkedAsk($0) }
        entries += visibleMessages.map { .message($0) }
        return entries.sorted { $0.sortDate < $1.sortDate }
    }

    var body: some View {
        VStack(spacing: 0) {
            chatNavBar

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if let loadError {
                            Text(loadError)
                                .font(.manrope(.caption))
                                .foregroundStyle(.orange)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 12)
                        }

                        if timelineEntries.isEmpty, loadError == nil {
                            Text("Say hi and coordinate how you can help.")
                                .font(.manrope(.subheadline))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                                .padding(.horizontal, 32)
                        }

                        ForEach(timelineEntries) { entry in
                            switch entry {
                            case .linkedAsk(let item):
                                linkedAskSystemRow(item)
                                    .id(entry.id)
                            case .message(let msg):
                                chatBubble(msg)
                                    .id(msg.id)
                            }
                        }

                        if isDemoReplying {
                            Text("\(otherUserName) is typing…")
                                .font(.manrope(.caption))
                                .foregroundStyle(.secondary)
                                .padding(.leading, 8)
                                .id("typing")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }
                .scrollDismissesKeyboard(.immediately)
                .onTapGesture {
                    composerFocused = false
                }
                .onChange(of: messages.count) { _, _ in
                    scrollToLatest(proxy)
                }
                .onChange(of: linkedItems.count) { _, _ in
                    scrollToLatest(proxy)
                }
                .onChange(of: isDemoReplying) { _, _ in
                    scrollToLatest(proxy)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    composerFocused = false
                }
                .font(.manrope(.body, weight: .semibold))
                .foregroundStyle(Constants.UI.helpCardTeal)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider()
                composerCard
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                    .background(Theme.surface)
            }
        }
        .confirmationDialog(
            "Why are you reporting this message?",
            isPresented: Binding(get: { messageToReport != nil }, set: { if !$0 { messageToReport = nil } }),
            titleVisibility: .visible,
            presenting: messageToReport
        ) { msg in
            ForEach(ReportReason.allCases) { reason in
                Button(reason.label) { reportMessage(msg, reason: reason) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert(
            "Thanks for letting us know",
            isPresented: Binding(get: { reportConfirmation != nil }, set: { if !$0 { reportConfirmation = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(reportConfirmation ?? "")
        }
        .onAppear { hideMainTabBar = true }
        .onDisappear {
            chatListener?.remove()
            chatListener = nil
        }
        .task {
            await loadLinkedItems()
            startListening()
        }
    }

    private func linkedAskSystemRow(_ item: ChatLinkedItem) -> some View {
        let kindLabel = item.sourceType == "helpCard" ? "HelpDeck ask" : "post"
        return VStack(spacing: 6) {
            Text(item.createdAt.timeAgoForPost())
                .font(.manrope(.caption2, weight: .medium))
                .foregroundStyle(.tertiary)

            NavigationLink {
                // Feed posts open the same Help card (post + comments) as the feed.
                // Help Deck asks keep their own "Help ask details" page.
                if item.sourceType == "helpCard" {
                    LinkedHelpDetailView(item: item)
                } else {
                    LinkedPostHelpCardView(postId: item.id)
                }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(otherUserName) requested help for this \(kindLabel)")
                        .font(.manrope(.caption, weight: .medium))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Image(systemName: item.sourceType == "helpCard" ? "rectangle.stack.fill" : "text.bubble.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Constants.UI.helpCardTeal)
                        Text(item.title)
                            .font(.manrope(.subheadline, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surfaceRaised)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plainTap)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func loadLinkedItems() async {
        var seeded: [ChatLinkedItem] = []
        let seedTitle = linkedPostTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !linkedPostId.isEmpty, !seedTitle.isEmpty {
            seeded = [
                ChatLinkedItem(
                    id: linkedPostId,
                    title: seedTitle,
                    sourceType: sourceType,
                    createdAt: Date()
                )
            ]
        }

        do {
            let snap = try await Firestore.firestore()
                .collection(Constants.FirestoreCollections.privateChats)
                .document(chatId)
                .getDocument()
            let data = snap.data() ?? [:]
            if let raw = data["linkedItems"] as? [[String: Any]], !raw.isEmpty {
                linkedItems = raw.compactMap { ChatLinkedItem(firestore: $0) }
            } else if let title = (data["postTitle"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !title.isEmpty {
                linkedItems = [
                    ChatLinkedItem(
                        id: data["postId"] as? String ?? linkedPostId,
                        title: title,
                        sourceType: data["sourceType"] as? String ?? sourceType,
                        createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                    )
                ]
            } else {
                linkedItems = seeded
            }
        } catch {
            linkedItems = seeded
            #if DEBUG
            print("[DirectChatView] loadLinkedItems: \(error)")
            #endif
        }
    }

    private func scrollToLatest(_ proxy: ScrollViewProxy) {
        let anchor: String? = {
            if isDemoReplying { return "typing" }
            return timelineEntries.last?.id
        }()
        guard let anchor else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo(anchor, anchor: .bottom)
        }
    }

    private var chatNavBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(Theme.surfaceRaised)
                    .clipShape(SwiftUI.Circle())
            }
            .buttonStyle(.plainTap)

            Spacer(minLength: 0)

            Text(otherUserName)
                .font(.manrope(.headline, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 0)

            ModerationMenuButton(
                target: ModerationTarget(
                    contentType: .user,
                    contentId: otherUserId,
                    authorId: otherUserId,
                    authorName: otherUserName,
                    contentText: messages.filter { !$0.isFromCurrentUser(currentUserId) }.suffix(5).map(\.text).joined(separator: "\n"),
                    parentId: chatId
                ),
                onBlocked: { dismiss() }
            ) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(Theme.surfaceRaised)
                    .clipShape(SwiftUI.Circle())
                    .accessibilityLabel("More options")
            }
            .frame(width: 38, height: 38)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.surface)
    }

    @ViewBuilder
    private func chatBubble(_ msg: StoredChatMessage) -> some View {
        let isMine = msg.isFromCurrentUser(currentUserId)
        HStack {
            if isMine { Spacer(minLength: 48) }
            Text(isMine ? msg.text : ContentFilter.masked(msg.text))
                .font(.manrope(.body))
                .foregroundStyle(isMine ? .white : .primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(isMine ? Constants.UI.helpCardTeal : Theme.surfaceRaised)
                )
                .contextMenu {
                    if !isMine {
                        Button(role: .destructive) {
                            messageToReport = msg
                        } label: {
                            Label("Report Message", systemImage: "flag")
                        }
                    }
                }
            if !isMine { Spacer(minLength: 48) }
        }
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
    }

    private func reportMessage(_ msg: StoredChatMessage, reason: ReportReason) {
        let target = ModerationTarget(
            contentType: .message,
            contentId: msg.id,
            authorId: otherUserId,
            authorName: otherUserName,
            contentText: msg.text,
            parentId: chatId
        )
        Task {
            do {
                try await moderationService.report(target, reason: reason)
                reportConfirmation = "We've hidden this message. Our team reviews every report within 24 hours."
            } catch {
                reportConfirmation = "We couldn't send your report. Please try again."
            }
        }
    }

    private var composerCard: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Type a message…", text: $draftText, axis: .vertical)
                .lineLimit(1...6)
                .font(.manrope(.body))
                .focused($composerFocused)
                .submitLabel(.send)
                .onSubmit { Task { await sendMessage() } }

            Button {
                Task { await sendMessage() }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(
                        draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending
                            ? Color(.systemGray3)
                            : Constants.UI.helpCardTeal
                    )
            }
            .buttonStyle(.plainTap)
            .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color(.systemGray4).opacity(0.8), lineWidth: 1)
        )
    }

    private func startListening() {
        chatListener?.remove()
        chatListener = messageRequestService.listenToChatMessages(chatId: chatId) { items in
            messages = items
            loadError = nil
        }
    }

    private func sendMessage() async {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }
        isSending = true
        draftText = ""
        defer { isSending = false }
        do {
            try await messageRequestService.sendChatMessage(chatId: chatId, text: text)
            if shouldSimulateReply {
                await sendDemoReplyIfNeeded()
            }
        } catch {
            loadError = error.localizedDescription
            draftText = text
        }
    }

    private func sendDemoReplyIfNeeded() async {
        guard !isDemoReplying else { return }
        isDemoReplying = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let reply = demoReplies.randomElement() ?? "Got it — I’ll follow up shortly."
        do {
            try await messageRequestService.sendDemoReply(
                chatId: chatId,
                otherUserId: otherUserId,
                text: reply
            )
        } catch {
            #if DEBUG
            print("[DirectChatView] demo reply: \(error)")
            #endif
        }
        isDemoReplying = false
    }
}

// MARK: - Chat timeline (messages + linked asks)

private enum ChatTimelineEntry: Identifiable {
    case linkedAsk(ChatLinkedItem)
    case message(StoredChatMessage)

    var id: String {
        switch self {
        case .linkedAsk(let item): return "ask-\(item.id)"
        case .message(let msg): return msg.id
        }
    }

    var sortDate: Date {
        switch self {
        case .linkedAsk(let item): return item.createdAt
        case .message(let msg): return msg.createdAt
        }
    }
}

// MARK: - Linked help timeline models

struct ChatLinkedItem: Identifiable, Hashable {
    let id: String
    let title: String
    let sourceType: String
    let createdAt: Date

    init(id: String, title: String, sourceType: String, createdAt: Date) {
        self.id = id
        self.title = title
        self.sourceType = sourceType
        self.createdAt = createdAt
    }

    init?(firestore data: [String: Any]) {
        guard let id = data["id"] as? String, !id.isEmpty else { return nil }
        let title = (data["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !title.isEmpty else { return nil }
        self.id = id
        self.title = title
        self.sourceType = data["sourceType"] as? String ?? "post"
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
    }
}

struct LinkedHelpDetailView: View {
    let item: ChatLinkedItem
    @State private var detailBody: String = ""
    @State private var isLoading = true

    private let teal = Constants.UI.helpCardTeal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(item.sourceType == "helpCard" ? "HelpDeck ask" : "Help post")
                    .font(.manrope(.caption, weight: .semibold))
                    .foregroundStyle(teal)

                Text(item.title)
                    .font(.manrope(.title2, weight: .bold))
                    .foregroundStyle(.primary)

                Text(item.createdAt.timeAgoForPost())
                    .font(.manrope(.caption))
                    .foregroundStyle(.secondary)

                if isLoading {
                    ProgressView()
                        .padding(.top, 12)
                } else if !detailBody.isEmpty {
                    Text(ContentFilter.masked(detailBody))
                        .font(.manrope(.body))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Open this chat to coordinate help on this ask.")
                        .font(.manrope(.subheadline))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background(Theme.background)
        .manropeNavigationTitle("Help ask details")
        .task { await loadDetail() }
    }

    private func loadDetail() async {
        isLoading = true
        defer { isLoading = false }
        do {
            if item.sourceType == "helpCard" {
                let doc = try await Firestore.firestore()
                    .collection("helpCards")
                    .document(item.id)
                    .getDocument()
                detailBody = doc.data()?["cardDescription"] as? String ?? ""
            } else {
                let doc = try await Firestore.firestore()
                    .collection("posts")
                    .document(item.id)
                    .getDocument()
                let title = doc.data()?["title"] as? String ?? ""
                let body = doc.data()?["body"] as? String ?? ""
                detailBody = [title, body]
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n\n")
            }
        } catch {
            detailBody = ""
        }
    }
}

/// Loads a feed post by id and shows the standard Help card (PostDetailView).
struct LinkedPostHelpCardView: View {
    let postId: String
    @State private var post: Post?
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if let post {
                PostDetailView(post: post)
            } else if failed {
                VStack(spacing: 14) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(Theme.textMuted)
                    Text("This post isn’t available anymore")
                        .font(.manrope(.headline, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("It may have been deleted or hidden.")
                        .font(.manrope(.subheadline))
                        .foregroundStyle(Theme.textSecondary)
                    Button("Go back") { dismiss() }
                        .font(.manrope(.subheadline, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(Color.white, in: Capsule())
                        .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background)
            }
        }
        .task {
            guard post == nil else { return }
            let fetched = try? await PostService().fetchPosts(ids: [postId])
            if let first = fetched?.first { post = first } else { failed = true }
        }
    }
}
