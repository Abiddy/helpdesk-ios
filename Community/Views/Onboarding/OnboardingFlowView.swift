//
//  OnboardingFlowView.swift
//  Helpdecks
//
//  First-launch onboarding (welcome → skills → locations → done).
//  Dark, minimal shell; Manrope only (no display serif).
//

import SwiftUI
import PhotosUI
import UIKit
import HelpDeskFonts

struct OnboardingFlowView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @EnvironmentObject var joinedCirclesStore: JoinedCirclesStore

    @StateObject private var circleService = CircleService()
    @State private var step = 0
    @State private var selectedLocationKeys: Set<String> = []
    @State private var selectedSkills: Set<String> = []
    @State private var locationSearchText = ""
    @State private var welcomePhotoItem: PhotosPickerItem?
    @State private var welcomePhotoData: Data?
    @State private var welcomePhotoUploadError: String?
    @State private var locationOptions: [Circle] = []
    @State private var isAdvancing = false

    private let background = Theme.background
    private let secondaryText = Color.white.opacity(0.62)
    private let brandGreen = Color(red: 0, green: 191 / 255, blue: 99 / 255)
    private let totalSteps = 4

    private var filteredLocationOptions: [Circle] {
        let q = locationSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return locationOptions }
        return locationOptions.filter { circle in
            circle.name.lowercased().contains(q)
                || (circle.country ?? "").lowercased().contains(q)
        }
    }

    private var progress: CGFloat {
        CGFloat(step + 1) / CGFloat(totalSteps)
    }

    private var canContinueLocations: Bool { !selectedLocationKeys.isEmpty }
    private var canContinueSkills: Bool { !selectedSkills.isEmpty }

    private var continueEnabled: Bool {
        guard !isAdvancing else { return false }
        switch step {
        case 1: return canContinueSkills
        case 2: return canContinueLocations
        default: return true
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            topChrome

            Group {
                switch step {
                case 0: welcomePage
                case 1: skillsPage
                case 2: locationsPage
                case 3: donePage
                default: welcomePage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.22), value: step)

            bottomBar
        }
        .background(background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { await loadLocationOptions() }
        .onChange(of: step) { _, newStep in
            if newStep != 2 { locationSearchText = "" }
        }
    }

    // MARK: - Chrome

    private var topChrome: some View {
        VStack(spacing: 0) {
            HStack {
                if step > 0 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { step -= 1 }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plainTap)
                    .accessibilityLabel("Back")
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                        .frame(height: 3)
                    Capsule()
                        .fill(brandGreen)
                        .frame(width: max(6, geo.size.width * progress), height: 3)
                        .animation(.easeInOut(duration: 0.25), value: progress)
                }
            }
            .frame(height: 3)
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .padding(.top, 4)
    }

    private var bottomBar: some View {
        Button {
            advance()
        } label: {
            HStack(spacing: 8) {
                if isAdvancing {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(step == 3 ? "Get started" : "Continue")
                        .font(.manrope(.body, weight: .bold))
                    if step < 3 {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                    }
                }
            }
            .foregroundStyle(continueEnabled ? Color.white : Color.white.opacity(0.35))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(
                Capsule(style: .continuous)
                    .fill(continueEnabled ? brandGreen : Color.white.opacity(0.12))
            )
        }
        .buttonStyle(.plainTap)
        .disabled(!continueEnabled)
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 28)
    }

    // MARK: - Pages

    private var welcomePage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            VStack(spacing: 14) {
                Text("Welcome to HelpDesk")
                    .font(.manrope(.title, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                Text("A community where everyone can ask and offer help.")
                    .font(.manrope(.body))
                    .foregroundStyle(secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .padding(.horizontal, 28)

            Spacer(minLength: 28)

            PhotosPicker(selection: $welcomePhotoItem, matching: .images) {
                ZStack {
                    if let welcomePhotoData, let ui = UIImage(data: welcomePhotoData) {
                        Image(uiImage: ui)
                            .resizable()
                            .scaledToFill()
                    } else {
                        SwiftUI.Circle()
                            .fill(Color.white.opacity(0.08))
                        Image(systemName: "camera.fill")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.45))
                    }
                }
                .frame(width: 112, height: 112)
                .clipShape(SwiftUI.Circle())
                .overlay(
                    SwiftUI.Circle()
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 1.5)
                )
            }
            .buttonStyle(.plainTap)

            Text("Add a profile photo (optional)")
                .font(.manrope(.subheadline, weight: .medium))
                .foregroundStyle(secondaryText)
                .padding(.top, 14)

            if let welcomePhotoUploadError {
                Text(welcomePhotoUploadError)
                    .font(.manrope(.caption))
                    .foregroundStyle(Color.orange.opacity(0.95))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .padding(.top, 10)
            }

            Spacer(minLength: 24)
            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: welcomePhotoItem) { _, item in
            Task {
                guard let item else {
                    await MainActor.run { welcomePhotoData = nil }
                    return
                }
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        welcomePhotoData = data
                        welcomePhotoUploadError = nil
                    }
                }
            }
        }
    }

    private var skillsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageCopy(
                    title: "What are your skills?",
                    subtitle: "Pick a few so people know how you can help—and so we can suggest the right groups."
                )

                SkillsPickerGrid(
                    selected: $selectedSkills,
                    accent: brandGreen,
                    onDark: true
                )

                if !selectedSkills.isEmpty {
                    Text("\(selectedSkills.count) selected · editable later in your profile")
                        .font(.manrope(.caption, weight: .medium))
                        .foregroundStyle(secondaryText)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var locationsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageCopy(
                    title: "Where are you?",
                    subtitle: "Follow a few places so local help shows up for you. You can change this anytime."
                )

                locationSearchField

                if filteredLocationOptions.isEmpty {
                    Text(locationOptions.isEmpty ? "Loading locations…" : "No locations match your search.")
                        .font(.manrope(.subheadline))
                        .foregroundStyle(secondaryText)
                        .padding(.top, 12)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(filteredLocationOptions, id: \.id) { circle in
                            OnboardingLocationRow(
                                circle: circle,
                                isSelected: selectedLocationKeys.contains(circle.name.lowercased()),
                                accent: brandGreen
                            ) {
                                toggleLocation(circle)
                            }

                            if circle.id != filteredLocationOptions.last?.id {
                                Divider()
                                    .overlay(Color.white.opacity(0.08))
                                    .padding(.leading, 58)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var locationSearchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(secondaryText)
            TextField(
                "",
                text: $locationSearchText,
                prompt: Text("Search locations").foregroundStyle(secondaryText.opacity(0.9))
            )
            .font(.manrope(.subheadline))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .foregroundStyle(.white)
            .tint(brandGreen)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var donePage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 12)

            pageCopy(
                title: "You’re ready",
                subtitle: "Explore groups, post for help, or offer what you know. Skills and places can be updated anytime from your profile."
            )

            VStack(spacing: 10) {
                doneRow(
                    title: "Skills",
                    detail: selectedSkills.isEmpty
                        ? "None yet"
                        : selectedSkills.sorted().prefix(4).joined(separator: " · ")
                            + (selectedSkills.count > 4 ? " +\(selectedSkills.count - 4)" : "")
                )
                doneRow(
                    title: "Places",
                    detail: "\(selectedLocationKeys.count) selected"
                )
            }

            Spacer(minLength: 12)
        }
        .padding(.horizontal, 24)
    }

    private func pageCopy(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.manrope(.title2, weight: .bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(subtitle)
                .font(.manrope(.body))
                .foregroundStyle(secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func doneRow(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.manrope(.caption, weight: .semibold))
                .foregroundStyle(secondaryText)
            Text(detail)
                .font(.manrope(.subheadline, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Actions

    private func loadLocationOptions() async {
        do {
            let remote = try await circleService.fetchLocationGroups(popularOnly: true)
            locationOptions = remote.sorted {
                let c0 = $0.country ?? ""
                let c1 = $1.country ?? ""
                if c0 != c1 { return c0.localizedCaseInsensitiveCompare(c1) == .orderedAscending }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        } catch {
            #if DEBUG
            print("[OnboardingFlowView] loadLocationOptions error: \(error)")
            #endif
        }
    }

    private func toggleLocation(_ circle: Circle) {
        let key = circle.name.lowercased()
        if selectedLocationKeys.contains(key) {
            selectedLocationKeys.remove(key)
        } else {
            selectedLocationKeys.insert(key)
        }
    }

    private func advance() {
        switch step {
        case 0:
            Task {
                isAdvancing = true
                welcomePhotoUploadError = nil
                authViewModel.profileActionError = nil
                if let data = welcomePhotoData, !data.isEmpty {
                    await authViewModel.uploadProfilePhoto(data: data)
                    if let err = authViewModel.profileActionError {
                        await MainActor.run {
                            welcomePhotoUploadError = err
                            isAdvancing = false
                        }
                        return
                    }
                }
                await MainActor.run {
                    isAdvancing = false
                    withAnimation(.easeInOut(duration: 0.22)) { step = 1 }
                }
            }
        case 1:
            guard canContinueSkills else { return }
            Task {
                isAdvancing = true
                await authViewModel.saveSkills(selectedSkills.sorted())
                await MainActor.run {
                    isAdvancing = false
                    withAnimation(.easeInOut(duration: 0.22)) { step = 2 }
                }
            }
        case 2:
            guard canContinueLocations else { return }
            withAnimation(.easeInOut(duration: 0.22)) { step = 3 }
        case 3:
            applyLocationSelections()
            Task {
                isAdvancing = true
                await authViewModel.saveSkills(selectedSkills.sorted())
                await MainActor.run {
                    isAdvancing = false
                    authViewModel.markOnboardingCompleted()
                }
            }
        default:
            break
        }
    }

    private func applyLocationSelections() {
        for circle in locationOptions where selectedLocationKeys.contains(circle.name.lowercased()) {
            joinedCirclesStore.setJoined(circle.id, true)
        }
    }
}

// MARK: - Location row

private struct OnboardingLocationRow: View {
    let circle: Circle
    let isSelected: Bool
    let accent: Color
    let onTap: () -> Void

    private var subtitle: String {
        if circle.isCountryLevelGroup { return "Countrywide" }
        return circle.country ?? circle.category
    }

    private var flagAssetName: String? {
        let iso = CountryFlagEmoji.isoAlpha2(from: circle.country)
        guard !iso.isEmpty else { return nil }
        return CountryFlagAsset.catalogImageName(isoAlpha2: iso)
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Group {
                    if let name = flagAssetName {
                        Image(name)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            SwiftUI.Circle().fill(Color.white.opacity(0.08))
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(accent)
                        }
                    }
                }
                .frame(width: 40, height: 40)
                .clipShape(SwiftUI.Circle())
                .overlay(
                    SwiftUI.Circle()
                        .strokeBorder(
                            isSelected ? accent.opacity(0.7) : Color.white.opacity(0.12),
                            lineWidth: isSelected ? 2 : 1
                        )
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(circle.name)
                        .font(.manrope(.body, weight: .semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                    Text(subtitle)
                        .font(.manrope(.caption))
                        .foregroundStyle(Color.white.opacity(0.5))
                }

                Spacer(minLength: 8)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected ? accent : Color.white.opacity(0.28))
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel(circle.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
