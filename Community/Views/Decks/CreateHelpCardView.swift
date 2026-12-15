//
//  CreateHelpCardView.swift
//  Helpdecks
//

import HelpDeskFonts
import PhotosUI
import SwiftUI
import UIKit

struct CreateHelpCardView: View {
    @Binding var isPresented: Bool
    @ObservedObject var helpCardService: HelpCardService
    @EnvironmentObject var locationService: LocationService
    @EnvironmentObject var authViewModel: AuthViewModel

    var circleId: String? = nil

    @State private var title = ""
    @State private var description = ""
    @State private var helpKind: HelpPostKind = .get
    @State private var selectedKeywords: Set<String> = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var selectedImageData: Data?
    @State private var isSubmitting = false
    @State private var submitError: String?
    @FocusState private var composeFocus: HelpDeckComposeFocus?

    private enum HelpDeckComposeFocus: Hashable {
        case title
        case description
    }

    private let teal = Constants.UI.helpCardTeal

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedDescription: String {
        description.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canPost: Bool {
        !trimmedTitle.isEmpty && !trimmedDescription.isEmpty && !isSubmitting
    }

    var body: some View {
        VStack(spacing: 0) {
            createHelpDeckTopChrome

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    authorRow
                    askOfferPicker
                    composerSection
                    keywordsSection
                    photoSection

                    if let submitError {
                        Text(submitError)
                            .font(.manrope(.caption))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Text("By posting, you agree to our Community Safety Guidelines.")
                        .font(.manrope(.caption2))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Constants.UI.feedNavBackground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPostPill
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    composeFocus = nil
                }
                .font(.manrope(.body, weight: .semibold))
                .foregroundStyle(teal)
            }
        }
        .task {
            locationService.startLocationUpdates()
        }
    }

    private var createHelpDeckTopChrome: some View {
        ZStack {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.28)) {
                        isPresented = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(teal)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plainTap)
                .accessibilityLabel("Close")

                Spacer(minLength: 0)
                Color.clear.frame(width: 44, height: 44)
            }

            Text("Create HelpDeck")
                .font(.manrope(.title3, weight: .bold))
                .foregroundStyle(teal)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(Constants.UI.feedNavBackground)
    }

    private var authorRow: some View {
        HStack(spacing: 12) {
            authorAvatar
                .frame(width: 46, height: 46)
                .clipShape(SwiftUI.Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(authViewModel.authService.currentUser?.name ?? "You")
                    .font(.manrope(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)

                Text("Posting to Community Feed")
                    .font(.manrope(.caption))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var authorAvatar: some View {
        if let urlString = authViewModel.authService.currentUser?.profilePictureURL,
           let url = URL(string: urlString), !urlString.isEmpty {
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

    private var avatarPlaceholder: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: "person.fill")
                .font(.system(size: 18))
                .foregroundStyle(Color(.systemGray2))
        }
    }

    private var askOfferPicker: some View {
        HStack(spacing: 10) {
            ForEach(HelpPostKind.allCases) { kind in
                let selected = helpKind == kind
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        helpKind = kind
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: kind.iconSystemName)
                            .font(.system(size: 14, weight: .semibold))
                        Text(kind.displayLabel)
                            .font(.manrope(.subheadline, weight: .bold))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .foregroundStyle(selected ? kind.badgeForegroundColor : Color.primary.opacity(0.88))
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
            Spacer(minLength: 0)
        }
    }

    private var composerSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack(alignment: .leading) {
                if title.isEmpty {
                    Text(helpKind == .get ? "What do you need?" : "What can you offer?")
                        .font(.manrope(.title3, weight: .bold))
                        .foregroundStyle(Color(.systemGray3))
                        .allowsHitTesting(false)
                }

                TextField("", text: $title)
                    .font(.manrope(.title3, weight: .bold))
                    .foregroundStyle(.primary)
                    .focused($composeFocus, equals: .title)
                    .submitLabel(.next)
            }

            ZStack(alignment: .topLeading) {
                if description.isEmpty {
                    Text(helpKind == .get ? "Describe what you need..." : "Describe what you can offer...")
                        .font(.manrope(.body))
                        .foregroundStyle(Color(.systemGray3))
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $description)
                    .scrollContentBackground(.hidden)
                    .font(.manrope(.body))
                    .foregroundStyle(.primary)
                    .focused($composeFocus, equals: .description)
                    .frame(minHeight: 120)
            }
        }
        .padding(20)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private var keywordsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            formLabel("HELP TAGS")
            Text(helpKind == .get
                 ? "What kind of help do you need? Pick up to \(HelpKeywordCatalog.maxKeywords)."
                 : "What kind of help are you offering? Pick up to \(HelpKeywordCatalog.maxKeywords).")
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)

            FlowSkillLayout(spacing: 8) {
                ForEach(HelpKeywordCatalog.suggested, id: \.self) { tag in
                    let on = selectedKeywords.contains(tag)
                    Button {
                        if on {
                            selectedKeywords.remove(tag)
                        } else if selectedKeywords.count < HelpKeywordCatalog.maxKeywords {
                            selectedKeywords.insert(tag)
                        }
                    } label: {
                        Text(tag)
                            .font(.manrope(.caption, weight: .semibold))
                            .foregroundStyle(on ? Color.white : .primary.opacity(0.8))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(on ? teal : Theme.surfaceRaised)
                            )
                    }
                    .buttonStyle(.plainTap)
                }
            }
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            formLabel("VISUAL SUPPORT")

            // maxSelectionCount must be > 1 so the system picker shows Add instead of auto-confirming on tap.
            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: 10,
                selectionBehavior: .ordered,
                matching: .images
            ) {
                Group {
                    if let selectedImageData,
                       let uiImage = UIImage(data: selectedImageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 180)
                            .clipped()
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "camera")
                                .font(.system(size: 28, weight: .regular))
                                .foregroundStyle(teal.opacity(0.7))
                            Text("Add image")
                                .font(.manrope(.subheadline, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 150)
                    }
                }
                .frame(maxWidth: .infinity)
                .background(Theme.background)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            Color(.systemGray3),
                            style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])
                        )
                )
            }
            .buttonStyle(.plainTap)
            .onChange(of: pickerItems) { _, newItems in
                Task { await loadPhoto(from: newItems.first) }
            }

            if selectedImageData != nil {
                Button("Remove image") {
                    selectedImageData = nil
                    pickerItems = []
                }
                .font(.manrope(.caption, weight: .medium))
                .foregroundStyle(.red)
            }
        }
    }

    private func formLabel(_ text: String) -> some View {
        Text(text)
            .font(.manrope(.caption2, weight: .semibold))
            .foregroundStyle(Color(.systemGray))
            .tracking(1.1)
    }

    private var bottomPostPill: some View {
        Button {
            composeFocus = nil
            Task { await submit() }
        } label: {
            HStack(spacing: 10) {
                if isSubmitting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text("Post to HelpDeck")
                        .font(.manrope(.subheadline, weight: .bold))
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .foregroundStyle(.white)
            .background(canPost ? teal : teal.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 14)
        }
        .buttonStyle(.plainTap)
        .disabled(!canPost)
        .background(Constants.UI.feedNavBackground.ignoresSafeArea(edges: .bottom))
    }

    private func loadPhoto(from item: PhotosPickerItem?) async {
        guard let item else {
            selectedImageData = nil
            return
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            if let uiImage = UIImage(data: data),
               let jpeg = uiImage.jpegData(compressionQuality: 0.82) {
                selectedImageData = jpeg
            } else {
                selectedImageData = data
            }
        } catch {
            #if DEBUG
            print("[CreateHelpCardView] loadPhoto: \(error)")
            #endif
        }
    }

    private func submit() async {
        guard canPost else { return }
        isSubmitting = true
        submitError = nil
        do {
            let lat = locationService.currentLocation?.coordinate.latitude
            let lng = locationService.currentLocation?.coordinate.longitude
            let locName = locationService.locationString

            _ = try await helpCardService.createCard(
                title: trimmedTitle,
                description: trimmedDescription,
                helpKind: helpKind,
                urgency: .normal, // Urgency is no longer offered; field kept for existing data.
                keywords: selectedKeywords.sorted(),
                latitude: lat,
                longitude: lng,
                locationName: locName,
                circleId: circleId,
                imageData: selectedImageData
            )
            withAnimation(.easeInOut(duration: 0.28)) {
                isPresented = false
            }
        } catch {
            submitError = error.localizedDescription
            #if DEBUG
            print("[CreateHelpCardView] submit error: \(error)")
            #endif
        }
        isSubmitting = false
    }
}
