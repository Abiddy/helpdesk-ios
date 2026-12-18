//
//  NotificationsView.swift
//  Helpdecks
//
//  In-app activity: help offers, mentions, likes, comments, follows, help matches.
//

import SwiftUI
import HelpDeskFonts

struct NotificationsView: View {
    @EnvironmentObject private var notificationService: NotificationService
    @Environment(\.dismiss) private var dismiss
    /// Switches the main tab bar to Messages (help offers live there).
    var onOpenMessages: () -> Void = {}

    @State private var openedPost: Post?
    @State private var showOpenedPost = false
    @State private var showSupport = false
    @State private var openingNotificationId: String?
    private let postService = PostService()

    private let accent = Constants.UI.helpCardTeal

    var body: some View {
        VStack(spacing: 0) {
            header

            if notificationService.isLoading && notificationService.notifications.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = notificationService.loadError,
                      notificationService.notifications.isEmpty {
                VStack(spacing: 12) {
                    Text("Couldn’t load notifications")
                        .font(.manrope(.headline, weight: .bold))
                    Text(err)
                        .font(.manrope(.caption))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                    Button("Try again") {
                        Task { await notificationService.refresh() }
                    }
                    .font(.manrope(.subheadline, weight: .semibold))
                    .foregroundStyle(accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if notificationService.notifications.isEmpty {
                emptyState
            } else {
                List {
                    Section {
                        ForEach(notificationService.notifications) { item in
                            notificationRow(item)
                                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                                .listRowSeparator(.visible)
                                .onTapGesture { open(item) }
                        }
                    } footer: {
                        Text(notificationTypesHelp)
                            .font(.manrope(.caption2))
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Theme.background)
        .navigationDestination(isPresented: $showSupport) {
            SupportChatView()
        }
        .navigationDestination(isPresented: $showOpenedPost) {
            if let openedPost {
                PostDetailView(post: openedPost)
            }
        }
        .navigationBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await notificationService.refresh()
            notificationService.startListening()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .background(Theme.surfaceRaised)
                    .clipShape(SwiftUI.Circle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Back")

            Text("Notifications")
                .font(.manrope(.title3, weight: .bold))

            Spacer()

            if notificationService.unreadCount > 0 {
                Button {
                    Task { await notificationService.markAllRead() }
                } label: {
                    Text("Mark all read")
                        .font(.manrope(.caption, weight: .semibold))
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plainTap)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 40)
            ZStack {
                SwiftUI.Circle()
                    .fill(Theme.surfaceRaised)
                    .frame(width: 88, height: 88)
                Image(systemName: "bell")
                    .font(.system(size: 32, weight: .regular))
                    .foregroundStyle(.secondary)
            }
            Text("You’re all caught up")
                .font(.manrope(.title3, weight: .bold))
            Text("When someone likes your post, comments, offers help, mentions you, or follows you, it shows up here.")
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func notificationRow(_ item: AppNotification) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.systemIcon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 36, height: 36)
                .background(accent.opacity(0.12))
                .clipShape(SwiftUI.Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.manrope(.subheadline, weight: item.isRead ? .medium : .bold))
                    .foregroundStyle(.primary)
                if !item.body.isEmpty {
                    Text(item.body)
                        .font(.manrope(.caption))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(item.createdAt.timeAgoForPost())
                    .font(.manrope(.caption2))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)

            if openingNotificationId == item.id {
                ProgressView()
                    .controlSize(.small)
                    .padding(.top, 6)
            } else if !item.isRead {
                SwiftUI.Circle()
                    .fill(accent)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
            } else if isTappable(item) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 6)
            }
        }
        .contentShape(Rectangle())
        .opacity(item.isRead ? 0.72 : 1)
    }

    // MARK: - Tap routing

    private enum Destination { case messages, post(String), support, none }

    private func destination(for item: AppNotification) -> Destination {
        switch item.type {
        case "offer_to_help", "mention", "offer_approved", "direct_message":
            return .messages
        case "support_reply":
            return .support
        case "like", "post_liked", "comment", "new_comment":
            if let postId = item.data["postId"], !postId.isEmpty { return .post(postId) }
            return .none
        default:
            return .none
        }
    }

    private func isTappable(_ item: AppNotification) -> Bool {
        if case .none = destination(for: item) { return false }
        return true
    }

    private func open(_ item: AppNotification) {
        Task { await notificationService.markRead(item) }
        switch destination(for: item) {
        case .messages:
            // Help offers are accepted / declined / chatted from the Messages inbox.
            onOpenMessages()
        case .post(let postId):
            guard openingNotificationId == nil else { return }
            openingNotificationId = item.id
            Task {
                defer { openingNotificationId = nil }
                if let post = try? await postService.fetchPosts(ids: [postId]).first {
                    openedPost = post
                    showOpenedPost = true
                }
            }
        case .support:
            showSupport = true
        case .none:
            break
        }
    }

    private var notificationTypesHelp: String {
        """
        You’ll be notified about: help offers on your posts, accepted help offers, mentions, likes, comments, new followers, and HelpDeck matches.
        """
    }
}
