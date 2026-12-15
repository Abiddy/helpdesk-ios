//
//  ModerationMenuButton.swift
//  Helpdecks
//
//  "…" menu with Report and Block actions for user-generated content.
//

import SwiftUI
import FirebaseAuth

struct ModerationMenuButton<Label: View>: View {
    let target: ModerationTarget
    var onBlocked: () -> Void = {}
    @ViewBuilder var label: () -> Label

    @EnvironmentObject private var moderationService: ModerationService

    @State private var showReportReasons = false
    @State private var showBlockConfirm = false
    @State private var resultMessage: String?

    private var reportTitle: String {
        switch target.contentType {
        case .post: return "Report Post"
        case .comment: return "Report Comment"
        case .helpCard: return "Report Help Card"
        case .message: return "Report Message"
        case .user: return "Report User"
        }
    }

    var body: some View {
        if target.authorId.isEmpty || target.authorId == Auth.auth().currentUser?.uid {
            EmptyView()
        } else {
            Menu {
                Button(role: .destructive) {
                    showReportReasons = true
                } label: {
                    SwiftUI.Label(reportTitle, systemImage: "flag")
                }
                Button(role: .destructive) {
                    showBlockConfirm = true
                } label: {
                    SwiftUI.Label("Block \(target.authorName)", systemImage: "hand.raised")
                }
            } label: {
                label()
            }
            .confirmationDialog("Why are you reporting this?", isPresented: $showReportReasons, titleVisibility: .visible) {
                ForEach(ReportReason.allCases) { reason in
                    Button(reason.label) { submitReport(reason) }
                }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog(
                "Block \(target.authorName)?",
                isPresented: $showBlockConfirm,
                titleVisibility: .visible
            ) {
                Button("Block", role: .destructive) { submitBlock() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You won't see their posts, comments, help cards, or messages. Our moderation team will be notified to review their content.")
            }
            .alert(
                "Thanks for letting us know",
                isPresented: Binding(get: { resultMessage != nil }, set: { if !$0 { resultMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(resultMessage ?? "")
            }
        }
    }

    private func submitReport(_ reason: ReportReason) {
        Task {
            do {
                try await moderationService.report(target, reason: reason)
                resultMessage = "We've hidden this from you. Our team reviews every report within 24 hours and removes content that breaks our Community Guidelines."
            } catch {
                resultMessage = "We couldn't send your report. Please try again, or email \(Constants.AppInfo.supportEmail)."
            }
        }
    }

    private func submitBlock() {
        Task {
            do {
                try await moderationService.block(target)
                onBlocked()
            } catch {
                resultMessage = "We couldn't block this user. Please try again."
            }
        }
    }
}

extension ModerationMenuButton where Label == ModerationEllipsisIcon {
    init(target: ModerationTarget, onBlocked: @escaping () -> Void = {}) {
        self.init(target: target, onBlocked: onBlocked) { ModerationEllipsisIcon() }
    }
}

struct ModerationEllipsisIcon: View {
    var body: some View {
        Image(systemName: "ellipsis")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
            .accessibilityLabel("More options")
    }
}

// MARK: - Blocked users list

struct BlockedUsersView: View {
    @EnvironmentObject private var moderationService: ModerationService
    @State private var users: [BlockedUserSummary] = []
    @State private var isLoading = true

    var body: some View {
        List {
            if isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if users.isEmpty {
                Text("You haven't blocked anyone.")
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(users) { user in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(user.name)
                                .font(.manrope(.subheadline, weight: .semibold))
                            if let handle = user.username, !handle.isEmpty {
                                Text(AuthorHandle.format(handle))
                                    .font(.manrope(.caption))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("Unblock") {
                            Task {
                                try? await moderationService.unblock(user.id)
                                users.removeAll { $0.id == user.id }
                            }
                        }
                        .font(.manrope(.subheadline, weight: .semibold))
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
        .brandedNavigationTitle("Blocked Users")
        .transparentNavigationBar()
        .task {
            users = await moderationService.fetchBlockedUsers()
            isLoading = false
        }
    }
}
