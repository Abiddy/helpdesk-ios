//
//  MakeAPostView.swift
//  Helpdecks
//
//  Create a feed post and share to up to 3 groups. Groups input with auto-search and pill badges.
//

import SwiftUI

struct MakeAPostView: View {
    @EnvironmentObject var feedViewModel: FeedViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var postBody = ""
    @State private var selectedGroups: [Circle] = []
    @State private var groupSearchText = ""
    @State private var isSearchFocused = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var allGroups: [Circle] = []
    @StateObject private var circleService = CircleService()

    private let maxGroups = 3

    private var filteredGroups: [Circle] {
        let query = groupSearchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return [] }
        let selectedIds = Set(selectedGroups.map { $0.id })
        return allGroups.filter { group in
            !selectedIds.contains(group.id) &&
            group.name.lowercased().contains(query)
        }
        .prefix(20)
        .map { $0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                groupsSection
                Section("Post") {
                    TextField("Title", text: $title)
                    TextEditor(text: $postBody)
                        .frame(minHeight: 120)
                }
                if let msg = errorMessage {
                    Section {
                        Text(msg)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .brandedNavigationTitle("Make a Post")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") { Task { await submit() } }
                        .disabled(!canSubmit || isSubmitting)
                        .fontWeight(.semibold)
                }
            }
            .transparentNavigationBar()
            .task {
                do {
                    let interest = try await circleService.fetchInterestGroups()
                    let location = try await circleService.fetchLocationGroups(popularOnly: false)
                    allGroups = interest + location
                } catch {
                    #if DEBUG
                    print("[MakeAPostView] load groups error: \(error)")
                    #endif
                }
            }
        }
    }

    private var canSubmit: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty &&
        !selectedGroups.isEmpty &&
        selectedGroups.count <= maxGroups
    }

    // MARK: - Groups Section

    private var groupsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("Groups")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)

                // Selected badges (pill-shaped, horizontal scroll)
                if !selectedGroups.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(selectedGroups, id: \.id) { group in
                                GroupBadge(group: group) {
                                    withAnimation {
                                        selectedGroups.removeAll { $0.id == group.id }
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // Search input (only show if under limit)
                if selectedGroups.count < maxGroups {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                            .font(.system(size: 16))
                        TextField("Search groups...", text: $groupSearchText)
                            .font(.body)
                            .autocorrectionDisabled()
                    }
                    .padding(10)
                    .background(Theme.surfaceRaised)
                    .cornerRadius(10)
                }

                if selectedGroups.count < maxGroups, !groupSearchText.isEmpty {
                    // Search results dropdown
                    VStack(spacing: 0) {
                        ForEach(filteredGroups, id: \.id) { group in
                            Button {
                                guard selectedGroups.count < maxGroups else { return }
                                guard !selectedGroups.contains(where: { $0.id == group.id }) else { return }
                                withAnimation {
                                    selectedGroups.append(group)
                                    groupSearchText = ""
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: group.iconName)
                                        .foregroundColor(.blue)
                                        .frame(width: 24)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(group.name)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.primary)
                                        if !group.category.isEmpty {
                                            Text(group.category)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(.blue)
                                        .font(.system(size: 20))
                                }
                                .padding(.vertical, 10)
                                .padding(.horizontal, 4)
                            }
                            .buttonStyle(.plainTap)

                            if group.id != filteredGroups.last?.id {
                                Divider()
                                    .padding(.leading, 34)
                            }
                        }
                    }
                    .background(Theme.surface)
                    .cornerRadius(10)
                }

                Text("Share to up to \(maxGroups) groups. Doesn't require joining.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            .listRowBackground(Color.clear)
        }
    }

    private func submit() async {
        guard canSubmit else { return }
        isSubmitting = true
        errorMessage = nil

        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        let trimmedBody = postBody.trimmingCharacters(in: .whitespaces)
        let shareId = selectedGroups.count > 1 ? UUID().uuidString : nil
        var successCount = 0

        for group in selectedGroups {
            let ok = await feedViewModel.createPost(
                circleId: group.id,
                circleName: group.name,
                title: trimmedTitle,
                body: trimmedBody,
                shareId: shareId
            )
            if ok { successCount += 1 }
        }

        isSubmitting = false
        if successCount > 0 {
            dismiss()
        } else if successCount < selectedGroups.count {
            errorMessage = "Some posts could not be created. Please try again."
        }
    }
}

// MARK: - Group Badge (pill with X)

struct GroupBadge: View {
    let group: Circle
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(group.name)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.secondary)
                    .symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.plainTap)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray5))
        .clipShape(Capsule())
    }
}

