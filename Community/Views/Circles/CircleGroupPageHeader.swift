//
//  CircleGroupPageHeader.swift
//  Helpdecks
//
//  Single banner card: flag or gradient fills the card; Join sits top-trailing; title / members / copy on bottom scrim.
//

import FirebaseAuth
import SwiftUI
import HelpDeskFonts

struct CircleGroupPageHeaderCard: View {
    let circle: Circle
    let isJoined: Bool
    let onToggleJoin: () -> Void

    private var isLocationGroup: Bool {
        circle.groupType == "location" && circle.country != nil
    }

    private var isoCode: String {
        CountryFlagEmoji.isoAlpha2(from: circle.country)
    }

    private var flagImageName: String? {
        guard !isoCode.isEmpty else { return nil }
        return CountryFlagAsset.catalogImageName(isoAlpha2: isoCode)
    }

    private var isAdmin: Bool {
        guard let uid = Auth.auth().currentUser?.uid else { return false }
        return circle.adminIds.contains(uid)
    }

    private var displayDescription: String {
        let d = circle.circleDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if !d.isEmpty { return d }
        if isLocationGroup, let c = circle.country, !c.isEmpty {
            return "Community in \(circle.name), \(c)."
        }
        return "Welcome to \(circle.name) on Helpdesk — share asks and offers, and stay connected."
    }

    private var helpdeskTitle: String {
        "Helpdesk \(circle.name)"
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            bannerBackground
                .frame(maxWidth: .infinity)
                .frame(height: Constants.UI.groupCoverPhotoHeight)
                .clipped()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.1),
                    Color.black.opacity(0.62),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            // Admin badge — top trailing (Join now lives below the banner)
            if isAdmin {
                VStack {
                    HStack(alignment: .center, spacing: 8) {
                        Spacer(minLength: 0)
                        Text("Admin")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white)
                            .clipShape(Capsule())
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 10)

                    Spacer(minLength: 0)
                }
            }

            // Title + members + description — tight stack at bottom
            VStack(alignment: .leading, spacing: 2) {
                Text(helpdeskTitle)
                    .font(.manrope(.title2, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(formattedMemberCount)
                        .font(.manrope(.body, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Members")
                        .font(.manrope(.caption, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.78))
                }

                Text(displayDescription)
                    .font(AppFonts.manrope(.caption))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineSpacing(1)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        // Full-bleed banner: no card rounding or border.
        .clipShape(Rectangle())
    }

    // MARK: Banner fill

    @ViewBuilder
    private var bannerBackground: some View {
        Group {
            if isLocationGroup, let name = flagImageName {
                Image(name)
                    .resizable()
                    .scaledToFill()
            } else if isLocationGroup {
                LinearGradient(
                    colors: [Color(white: 0.22), Color(white: 0.12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: interestGradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var interestGradientColors: [Color] {
        switch circle.category.lowercased() {
        case "tech":
            return [Color(red: 0.45, green: 0.25, blue: 0.75), Color(red: 0.95, green: 0.45, blue: 0.25)]
        case "medical":
            return [Color(red: 0.75, green: 0.15, blue: 0.22), Color(red: 0.95, green: 0.35, blue: 0.4)]
        case "legal":
            return [Color(red: 0.85, green: 0.45, blue: 0.12), Color(red: 0.55, green: 0.28, blue: 0.08)]
        case "business":
            return [Color(red: 0.35, green: 0.22, blue: 0.65), Color(red: 0.55, green: 0.42, blue: 0.88)]
        case "classified":
            return [Color(red: 0.18, green: 0.48, blue: 0.32), Color(red: 0.42, green: 0.72, blue: 0.48)]
        case "education":
            return [Color(red: 0.08, green: 0.42, blue: 0.48), Color(red: 0.28, green: 0.68, blue: 0.72)]
        case "promotions":
            return [Color(red: 0.62, green: 0.18, blue: 0.48), Color(red: 0.92, green: 0.42, blue: 0.62)]
        default:
            return [Color(red: 0.42, green: 0.18, blue: 0.55), Color(red: 0.92, green: 0.42, blue: 0.22)]
        }
    }

    private var formattedMemberCount: String {
        let n = max(0, circle.followerCount)
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }

}
