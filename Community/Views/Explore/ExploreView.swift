//
//  ExploreView.swift
//  Helpdecks
//
//  Shared group-browsing components (search bar, cells, formatting)
//  used by the Groups page. The Explore tab has been removed.
//

import SwiftUI
import HelpDeskFonts

private let exploreGroupsGridColumns: [GridItem] = [
    GridItem(.flexible(), spacing: 14),
    GridItem(.flexible(), spacing: 14),
]

// MARK: - Search bar

struct ExploreGroupsSearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color(.systemGray))

            TextField("Search community groups...", text: $text)
                .font(.manrope(.body))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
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

// MARK: - Collapsible section header

struct ExploreCollapsibleSection<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text(title)
                    .font(AppFonts.manrope(.title3, weight: .bold))
                    .foregroundStyle(.primary)

                Spacer(minLength: 12)

                Button {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(isExpanded ? "Collapse" : "Expand")
                            .font(.manrope(.caption, weight: .medium))
                            .foregroundStyle(.secondary)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plainTap)
            }

            if isExpanded {
                content()
            }
        }
    }
}

// MARK: - Interest square cell

struct ExploreInterestSquareCell: View {
    let circle: Circle

    private var accent: Color {
        switch circle.category.lowercased() {
        case "tech": return Color(red: 0.22, green: 0.45, blue: 0.95)
        case "medical": return Color(red: 0.88, green: 0.28, blue: 0.32)
        case "legal": return Color(red: 0.92, green: 0.62, blue: 0.18)
        case "business": return Color(red: 0.45, green: 0.32, blue: 0.82)
        case "classified": return Color(red: 0.18, green: 0.58, blue: 0.38)
        case "education": return Color(red: 0.12, green: 0.58, blue: 0.62)
        case "promotions": return Color(red: 0.78, green: 0.32, blue: 0.58)
        default: return Color(red: 0.22, green: 0.45, blue: 0.95)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: circle.iconName)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 52, height: 52)
                .background(accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(circle.name)
                .font(AppFonts.manrope(.headline, weight: .bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Text(ExploreGroupFormatting.followers(circle.followerCount, fallbackName: circle.name))
                .font(.manrope(.caption))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 10)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }
}

// MARK: - Country row cell

struct ExploreCountryRowCell: View {
    let circle: Circle
    let isJoined: Bool
    let onJoinTap: () -> Void

    private var isoCode: String {
        CountryFlagEmoji.isoAlpha2(from: circle.country)
    }

    private var flagAssetName: String? {
        guard !isoCode.isEmpty else { return nil }
        return CountryFlagAsset.catalogImageName(isoAlpha2: isoCode)
    }

    var body: some View {
        HStack(spacing: 14) {
            NavigationLink(destination: CircleFeedView(circle: circle)) {
                HStack(spacing: 14) {
                    flagView
                        .frame(width: 48, height: 48)
                        .clipShape(SwiftUI.Circle())
                        .overlay(
                            SwiftUI.Circle()
                                .strokeBorder(Theme.hairline, lineWidth: 1)
                        )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(circle.name)
                            .font(AppFonts.manrope(.headline, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Text(ExploreGroupFormatting.locationSubtitle(for: circle))
                            .font(.manrope(.caption2, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .tracking(0.6)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plainTap)

            Button(action: onJoinTap) {
                Image(systemName: isJoined ? "checkmark" : "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isJoined ? Color(.systemGray) : .primary)
                    .frame(width: 44, height: 44)
                    .background(Theme.background)
                    .clipShape(SwiftUI.Circle())
                    .overlay(
                        SwiftUI.Circle()
                            .strokeBorder(Color(.systemGray4), lineWidth: 1)
                    )
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel(isJoined ? "Joined \(circle.name)" : "Join \(circle.name)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var flagView: some View {
        if let name = flagAssetName {
            Image(name)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color(.systemGray5)
                Text(CountryFlagEmoji.emoji(from: circle.country))
                    .font(.system(size: 22))
            }
        }
    }
}

// MARK: - Featured community card

struct ExploreFeaturedCommunityCard: View {
    let circle: Circle

    private let exploreBrown = Color(red: 0.55, green: 0.38, blue: 0.22)
    private let forestGreen = Color(red: 0.06, green: 0.24, blue: 0.20)
    private let forestGreenLight = Color(red: 0.12, green: 0.38, blue: 0.30)

    private var memberCountLabel: String {
        let count = max(0, circle.followerCount)
        if count >= 1000 {
            return String(format: "+%.1fk", Double(count) / 1000.0)
        }
        return "+\(count)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("HOT TREND")
                    .font(.manrope(.caption2, weight: .bold))
                    .tracking(0.8)
            }
            .foregroundStyle(.white.opacity(0.95))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.16))
            .clipShape(Capsule())

            Text(circle.name)
                .font(AppFonts.manrope(.title2, weight: .bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(circle.circleDescription.isEmpty
                 ? "Join members discussing topics, sharing advice, and staying connected in your community."
                 : circle.circleDescription)
                .font(.manrope(.subheadline))
                .foregroundStyle(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .center) {
                memberAvatarStack

                Spacer(minLength: 12)

                Text("Explore Now")
                    .font(.manrope(.subheadline, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(exploreBrown)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [forestGreenLight, forestGreen],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var memberAvatarStack: some View {
        HStack(spacing: -10) {
            ForEach(0..<3, id: \.self) { index in
                ZStack {
                    SwiftUI.Circle()
                        .fill(avatarColor(index))
                    Image(systemName: "person.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .frame(width: 32, height: 32)
                .overlay(
                    SwiftUI.Circle()
                        .strokeBorder(forestGreen, lineWidth: 2)
                )
            }

            Text(memberCountLabel)
                .font(.manrope(.caption, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.leading, 6)
        }
    }

    private func avatarColor(_ index: Int) -> Color {
        switch index {
        case 0: return Color(red: 0.85, green: 0.55, blue: 0.45)
        case 1: return Color(red: 0.45, green: 0.65, blue: 0.85)
        default: return Color(red: 0.55, green: 0.75, blue: 0.55)
        }
    }
}

// MARK: - Formatting helpers

enum ExploreGroupFormatting {
    /// Shows the live Firestore member count (no fake defaults).
    static func followers(_ count: Int, fallbackName: String = "") -> String {
        let resolved = max(0, count)
        if resolved >= 1000 {
            return String(format: "%.1fK members", Double(resolved) / 1000.0)
        }
        return "\(resolved) \(resolved == 1 ? "member" : "members")"
    }

    /// Kept for any legacy call sites; prefer real `followerCount` from Firestore.
    static func defaultFollowerCount(for name: String) -> Int {
        0
    }

    static func countryLabel(_ country: String?) -> String {
        guard let country, !country.isEmpty else { return "" }
        switch country.lowercased() {
        case "us", "usa": return "UNITED STATES"
        case "uae": return "UNITED ARAB EMIRATES"
        default: return country.uppercased()
        }
    }

    static func locationSubtitle(for circle: Circle) -> String {
        if circle.isCountryLevelGroup {
            return "COUNTRYWIDE"
        }
        return countryLabel(circle.country)
    }
}
