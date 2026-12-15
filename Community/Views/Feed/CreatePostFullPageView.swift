//
//  CreatePostFullPageView.swift
//  Helpdecks
//
//  Threads-style full-screen composer: avatar + name, optional Link group badge,
//  body, image attach toolbar, Post.
//

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit
import HelpDeskFonts

struct PostableGroup: Identifiable, Hashable {
    let id: String
    let name: String
    let country: String?
}

struct CreatePostFullPageView: View {
    @Binding var isPresented: Bool
    /// When opened from a group page, that group starts pre-linked (still editable).
    var preselectedGroup: PostableGroup? = nil
    @EnvironmentObject var feedViewModel: FeedViewModel
    @EnvironmentObject var authViewModel: AuthViewModel
    @FocusState private var isBodyFocused: Bool
    @StateObject private var circleService = CircleService()

    @State private var postBody = ""
    @State private var helpKind: HelpPostKind = .get
    @State private var groups: [PostableGroup] = []
    @State private var selectedIds: Set<String> = []
    @State private var isLoadingGroups = true
    @State private var isSubmitting = false
    @State private var showDiscardConfirm = false
    @State private var showPostConfirm = false
    @State private var showSelectGroups = false
    @State private var submitError: String?

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var selectedImageData: [Data] = []

    private let maxGroups = 1
    private let maxImages = 6
    private let bodyMaxLength = 2000
    private let teal = Constants.UI.helpCardTeal
    private let ink = Theme.textPrimary

    private var trimmedBody: String {
        postBody.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasDraft: Bool {
        !trimmedBody.isEmpty || !selectedIds.isEmpty || !selectedImageData.isEmpty || helpKind != .get
    }

    private var canPost: Bool {
        (!trimmedBody.isEmpty || !selectedImageData.isEmpty) &&
            selectedIds.count <= maxGroups &&
            !isSubmitting
    }

    private var selectedGroups: [PostableGroup] {
        groups.filter { selectedIds.contains($0.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var linkedGroup: PostableGroup? {
        selectedGroups.first
    }

    private var displayName: String {
        authViewModel.authService.currentUser?.username
            ?? authViewModel.authService.currentUser?.name
            ?? "You"
    }

    private var promptPlaceholder: String {
        switch helpKind {
        case .get: return "What do you need?"
        case .give: return "What can you offer?"
        }
    }

    private var confirmationMessage: String {
        let kind = helpKind == .get ? "ask" : "offer"
        if let linkedGroup {
            return "This \(kind) post will appear on your profile and be linked to \(linkedGroup.name)."
        }
        return "This \(kind) post will appear on your profile and in your followers' feeds."
    }

    var body: some View {
        VStack(spacing: 0) {
            topChrome

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    authorRow
                    helpKindTags
                    bodyEditor
                    imageThumbnails
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)

            bottomBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .task { await loadGroups() }
        .fullScreenCover(isPresented: $showSelectGroups) {
            SelectGroupsView(
                groups: groups,
                isLoading: isLoadingGroups,
                selectedIds: $selectedIds,
                maxGroups: maxGroups,
                accent: teal,
                title: "Link group",
                subtitle: "Your post stays on your profile and also shows in the group you link."
            )
        }
        .alert("Discard this post?", isPresented: $showDiscardConfirm) {
            Button("Discard", role: .destructive) {
                withAnimation(.easeInOut(duration: 0.28)) {
                    isPresented = false
                }
            }
            Button("Keep editing", role: .cancel) {}
        } message: {
            Text("You have text, images, or a linked group that will be lost.")
        }
        .alert("Share this post?", isPresented: $showPostConfirm) {
            Button("Post") {
                Task { await submit() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(confirmationMessage)
        }
        .alert("Couldn’t post", isPresented: Binding(
            get: { submitError != nil },
            set: { if !$0 { submitError = nil } }
        )) {
            Button("OK", role: .cancel) { submitError = nil }
        } message: {
            Text(submitError ?? "")
        }
        .onChange(of: pickerItems) { _, newItems in
            Task { await loadPhotos(from: newItems) }
        }
    }

    // MARK: - Top chrome

    private var topChrome: some View {
        ZStack {
            HStack {
                Button {
                    if hasDraft {
                        showDiscardConfirm = true
                    } else {
                        withAnimation(.easeInOut(duration: 0.28)) {
                            isPresented = false
                        }
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(ink.opacity(0.75))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plainTap)
                .accessibilityLabel("Close")

                Spacer(minLength: 0)
                Color.clear.frame(width: 44, height: 44)
            }

            Text("New post")
                .font(.manrope(.title3, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    // MARK: - Author + Link group badge

    private var authorRow: some View {
        HStack(spacing: 10) {
            authorAvatar

            Text(displayName)
                .font(AppFonts.manrope(.headline, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(1)

            linkGroupBadge

            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }

    private var linkGroupBadge: some View {
        Button {
            isBodyFocused = false
            showSelectGroups = true
        } label: {
            HStack(spacing: 5) {
                if let linkedGroup {
                    Image(systemName: linkedGroup.country != nil ? "mappin.and.ellipse" : "person.3.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text(linkedGroup.name)
                        .font(AppFonts.manrope(.caption, weight: .semibold))
                        .lineLimit(1)
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("Link group")
                        .font(AppFonts.manrope(.caption, weight: .semibold))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(linkedGroup == nil ? ink.opacity(0.65) : teal)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(linkedGroup == nil ? Theme.surfaceRaised : teal.opacity(0.12))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        linkedGroup == nil ? Theme.hairline : teal.opacity(0.28),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel(linkedGroup == nil ? "Link group" : "Change linked group")
        .accessibilityValue(linkedGroup?.name ?? "None")
    }

    private var authorAvatar: some View {
        Group {
            if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
               let url = URL(string: urlString),
               !urlString.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        avatarPlaceholder
                    }
                }
            } else {
                avatarPlaceholder
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(SwiftUI.Circle())
        .overlay(SwiftUI.Circle().strokeBorder(Theme.hairline, lineWidth: 1))
    }

    private var avatarPlaceholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 16))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    // MARK: - Ask / Offer tags

    private var helpKindTags: some View {
        HStack(spacing: 10) {
            ForEach(HelpPostKind.allCases) { kind in
                helpKindTag(kind)
            }
            Spacer(minLength: 0)
        }
    }

    private func helpKindTag(_ kind: HelpPostKind) -> some View {
        let selected = helpKind == kind

        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                helpKind = kind
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: kind.iconSystemName)
                    .font(.system(size: 14, weight: .semibold))
                Text(kind.displayLabel)
                    .font(AppFonts.manrope(.subheadline, weight: .bold))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(selected ? kind.badgeForegroundColor : ink.opacity(0.88))
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? kind.badgeBackgroundColor : Theme.surfaceRaised)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(selected ? kind.badgeBorderColor : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel(kind.displayLabel)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Body

    private var bodyEditor: some View {
        ZStack(alignment: .topLeading) {
            if postBody.isEmpty {
                Text(promptPlaceholder)
                    .font(AppFonts.manrope(.title3))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.top, 8)
                    .padding(.leading, 1)
                    .allowsHitTesting(false)
                    .animation(.none, value: promptPlaceholder)
            }

            TextEditor(text: $postBody)
                .scrollContentBackground(.hidden)
                .font(AppFonts.manrope(.title3))
                .foregroundStyle(ink)
                .frame(minHeight: 160)
                .focused($isBodyFocused)
                .onChange(of: postBody) { _, new in
                    if new.count > bodyMaxLength {
                        postBody = String(new.prefix(bodyMaxLength))
                    }
                }
        }
        .padding(.top, 4)
    }

    // MARK: - Images

    @ViewBuilder
    private var imageThumbnails: some View {
        if !selectedImageData.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(selectedImageData.enumerated()), id: \.offset) { index, data in
                        ZStack(alignment: .topTrailing) {
                            if let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 96, height: 96)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            } else {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color(.systemGray5))
                                    .frame(width: 96, height: 96)
                            }

                            Button {
                                removeImage(at: index)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, Color.black.opacity(0.55))
                            }
                            .buttonStyle(.plainTap)
                            .offset(x: 4, y: -4)
                            .accessibilityLabel("Remove image")
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: maxImages,
                selectionBehavior: .ordered,
                matching: .images
            ) {
                Image(systemName: "photo.badge.plus")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Add images")

            if !selectedImageData.isEmpty {
                Text("\(selectedImageData.count) photo\(selectedImageData.count == 1 ? "" : "s")")
                    .font(.manrope(.caption, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Button {
                isBodyFocused = false
                showPostConfirm = true
            } label: {
                Group {
                    if isSubmitting {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Post")
                            .font(.manrope(.subheadline, weight: .bold))
                    }
                }
                .foregroundStyle(canPost ? Color.black : Theme.textMuted)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(
                    Capsule(style: .continuous)
                        .fill(canPost ? Color.white : Theme.surfaceRaised)
                )
            }
            .buttonStyle(.plainTap)
            .disabled(!canPost || isSubmitting)
            .accessibilityHint(
                canPost
                    ? "Shows a confirmation before publishing"
                    : "Enter a message or add an image to post"
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(
            Theme.background
                .shadow(color: .black.opacity(0.06), radius: 10, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Data

    private func loadGroups() async {
        isLoadingGroups = true
        var merged: [PostableGroup] = []

        do {
            let interest = try await circleService.fetchInterestGroups()
            let location = try await circleService.fetchLocationGroups(popularOnly: false)
            for circle in interest + location {
                merged.append(
                    PostableGroup(
                        id: circle.id,
                        name: circle.name,
                        country: circle.country
                    )
                )
            }

            let remote = try await circleService.fetchPublicCircles()
            let existing = Set(merged.map { $0.name.lowercased() })
            for circle in remote {
                let lower = circle.name.lowercased()
                if existing.contains(lower) { continue }
                merged.append(
                    PostableGroup(
                        id: circle.id,
                        name: circle.name,
                        country: circle.country
                    )
                )
            }
        } catch {
            #if DEBUG
            print("[CreatePostFullPageView] loadGroups: \(error)")
            #endif
        }

        if let preselectedGroup, !merged.contains(where: { $0.id == preselectedGroup.id }) {
            merged.append(preselectedGroup)
        }

        merged.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        groups = merged
        if let preselectedGroup {
            selectedIds = [preselectedGroup.id]
        }
        isLoadingGroups = false
    }

    private func loadPhotos(from items: [PhotosPickerItem]) async {
        var loaded: [Data] = []
        var firstError: String?
        for item in items.prefix(maxImages) {
            do {
                let data = try await Self.loadImageData(from: item)
                loaded.append(data)
            } catch {
                if firstError == nil {
                    firstError = error.localizedDescription
                }
                #if DEBUG
                print("[CreatePostFullPageView] loadPhotos: \(error)")
                #endif
            }
        }
        selectedImageData = loaded
        if loaded.isEmpty, let firstError {
            submitError = "Couldn't add photo: \(firstError)"
        }
    }

    /// Robust PhotosPicker load — HEIC/JPEG → compressed JPEG Data.
    private static func loadImageData(from item: PhotosPickerItem) async throws -> Data {
        if let image = try await item.loadTransferable(type: PickerUIImage.self),
           let jpeg = image.uiImage.jpegData(compressionQuality: 0.82) {
            return jpeg
        }
        if let data = try await item.loadTransferable(type: Data.self), !data.isEmpty {
            if let image = UIImage(data: data),
               let jpeg = image.jpegData(compressionQuality: 0.82) {
                return jpeg
            }
            return data
        }
        throw PostError.uploadFailed
    }

    private func removeImage(at index: Int) {
        guard selectedImageData.indices.contains(index) else { return }
        selectedImageData.remove(at: index)
        if pickerItems.indices.contains(index) {
            pickerItems.remove(at: index)
        } else if selectedImageData.isEmpty {
            pickerItems = []
        }
    }

    private func titleAndBody(from text: String) -> (String, String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return ("", "") }

        if trimmed.count <= 100 && !trimmed.contains("\n") {
            return (trimmed, "")
        }

        let lines = trimmed.components(separatedBy: .newlines)
        let firstLine = lines.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? trimmed

        if firstLine.count <= 100, lines.count > 1 {
            let rest = lines.dropFirst()
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (firstLine, rest)
        }

        let prefix = String(trimmed.prefix(100))
        if let space = prefix.lastIndex(of: " "), space > prefix.startIndex {
            let title = String(prefix[..<space])
            let rest = String(trimmed[space...]).trimmingCharacters(in: .whitespacesAndNewlines)
            return (title, rest)
        }

        let title = String(trimmed.prefix(100))
        let rest = String(trimmed.dropFirst(100)).trimmingCharacters(in: .whitespacesAndNewlines)
        return (title, rest)
    }

    private func submit() async {
        guard canPost else { return }
        submitError = nil
        isSubmitting = true
        let (title, body) = titleAndBody(from: trimmedBody)
        let picks = groups.filter { selectedIds.contains($0.id) }
        let ok = await feedViewModel.createPost(
            linkedCircles: picks.map { LinkedCircle(id: $0.id, name: $0.name) },
            title: title,
            body: body,
            helpKind: helpKind,
            imageDataList: selectedImageData
        )
        isSubmitting = false

        if !ok {
            submitError = feedViewModel.errorMessage ?? "Something went wrong. Try again."
        } else {
            withAnimation(.easeInOut(duration: 0.28)) {
                isPresented = false
            }
        }
    }
}

/// PhotosPicker Transferable for UIImage-backed library assets (HEIC + JPEG).
private struct PickerUIImage: Transferable {
    let uiImage: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            guard let image = UIImage(data: data) else {
                throw PostError.uploadFailed
            }
            return PickerUIImage(uiImage: image)
        }
        DataRepresentation(importedContentType: .jpeg) { data in
            guard let image = UIImage(data: data) else {
                throw PostError.uploadFailed
            }
            return PickerUIImage(uiImage: image)
        }
        DataRepresentation(importedContentType: .heic) { data in
            guard let image = UIImage(data: data) else {
                throw PostError.uploadFailed
            }
            return PickerUIImage(uiImage: image)
        }
        DataRepresentation(importedContentType: .png) { data in
            guard let image = UIImage(data: data) else {
                throw PostError.uploadFailed
            }
            return PickerUIImage(uiImage: image)
        }
    }
}

// MARK: - Link Group picker (single select)

struct SelectGroupsView: View {
    let groups: [PostableGroup]
    let isLoading: Bool
    @Binding var selectedIds: Set<String>
    let maxGroups: Int
    let accent: Color
    var title: String = "Link group"
    var subtitle: String = "Your post stays on your profile and also shows in the group you link."
    /// Called with the confirmed selection when Done is tapped (e.g. to persist edits).
    var onDone: ((Set<String>) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var draftIds: Set<String> = []
    @State private var searchText = ""

    private var filteredGroups: [PostableGroup] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: [PostableGroup]
        if q.isEmpty {
            base = groups
        } else {
            base = groups.filter {
                $0.name.localizedCaseInsensitiveContains(q)
                    || ($0.country?.localizedCaseInsensitiveContains(q) ?? false)
            }
        }
        return base.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.manrope(.title, weight: .bold))
                    .foregroundStyle(Color.primary)
                Text(subtitle)
                    .font(AppFonts.manrope(.subheadline))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 14)

            searchField
                .padding(.horizontal, 20)
                .padding(.bottom, 10)

            listContent

            footer
        }
        .background(Theme.background)
        .onAppear { draftIds = selectedIds }
    }

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.primary.opacity(0.8))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Back")

            Spacer()

            if !draftIds.isEmpty {
                Button("Clear") {
                    draftIds = []
                }
                .font(AppFonts.manrope(.subheadline, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.trailing, 16)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search groups", text: $searchText)
                .font(AppFonts.manrope(.subheadline))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.surfaceRaised)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private var listContent: some View {
        if isLoading {
            Spacer()
            ProgressView()
            Spacer()
        } else if filteredGroups.isEmpty {
            Spacer()
            Text(groups.isEmpty ? "No groups available" : "No matching groups")
                .font(AppFonts.manrope(.subheadline))
                .foregroundStyle(.secondary)
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredGroups) { group in
                        groupRow(group)
                        if group.id != filteredGroups.last?.id {
                            Divider().padding(.leading, 72)
                        }
                    }
                }
                .padding(.bottom, 12)
            }
        }
    }

    private func groupRow(_ group: PostableGroup) -> some View {
        let selected = draftIds.contains(group.id)

        return Button {
            toggle(group.id)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    SwiftUI.Circle()
                        .fill(accent.opacity(0.12))
                        .frame(width: 44, height: 44)
                    Image(systemName: group.country != nil ? "mappin.and.ellipse" : "person.3.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name)
                        .font(AppFonts.manrope(.body, weight: .semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    if let country = group.country, !country.isEmpty {
                        Text(country)
                            .font(AppFonts.manrope(.caption))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Interest group")
                            .font(AppFonts.manrope(.caption))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundStyle(selected ? accent : Color(.systemGray3))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel(group.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                selectedIds = draftIds
                onDone?(draftIds)
                dismiss()
            } label: {
                Text("Done")
                    .font(AppFonts.manrope(.body, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plainTap)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .background(
            Theme.background
                .shadow(color: .black.opacity(0.06), radius: 10, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func toggle(_ id: String) {
        if draftIds.contains(id) {
            draftIds.remove(id)
        } else if maxGroups <= 1 {
            draftIds = [id]
        } else if draftIds.count < maxGroups {
            draftIds.insert(id)
        }
    }
}
