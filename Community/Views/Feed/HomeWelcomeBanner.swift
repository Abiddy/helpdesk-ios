//
//  HomeWelcomeBanner.swift
//  Helpdecks
//
//  Matched to BannerWelcome.dc.html / BannerAskOffer.dc.html / BannerGroups.dc.html
//

import SwiftUI
import HelpDeskFonts

struct HomeWelcomeBanner: View {
    var onCreatePost: () -> Void
    var onExploreGroups: () -> Void
    var onDismiss: (() -> Void)? = nil

    private let brandGreen = Color(red: 34 / 255, green: 179 / 255, blue: 94 / 255)   // #22B35E
    private let deepGreen = Color(red: 14 / 255, green: 107 / 255, blue: 52 / 255)    // #0E6B34
    private let groupsBg = Color(red: 15 / 255, green: 61 / 255, blue: 36 / 255)      // #0F3D24
    private let askBg = Theme.greenTint      // #E9F7EF
    private let ink = Theme.textPrimary            // #102016
    private let label = Theme.textSecondary          // #3B4A42
    private let muted = Theme.textSecondary         // #5C6B63
    private let askIconBg = Theme.amberTint  // #FFF1DC
    private let askIcon = Theme.amberInk
    private let offerIconBg = Theme.greenTint// #DDF4E6
    private let offerIcon = Theme.greenInk
    private let groupsSub = Color(red: 212 / 255, green: 235 / 255, blue: 221 / 255)  // #D4EBDD

    var body: some View {
        // Each card has a fixed height and the page dots sit in their own strip
        // below it, so the paged TabView never clips the rounded corners.
        VStack(spacing: 14) {
            TabView(selection: $page) {
                bannerPage(welcomeCard).tag(0)
                bannerPage(askOfferCard).tag(1)
                bannerPage(groupsCard).tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: Self.cardHeight)

            // Our own page dots, with clear space below the card.
            HStack(spacing: 7) {
                ForEach(0..<3, id: \.self) { i in
                    SwiftUI.Circle()
                        .fill(Theme.textPrimary.opacity(page == i ? 1 : 0.25))
                        .frame(width: 7, height: 7)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: page)
            .accessibilityHidden(true)
        }
        // Large accessibility text would overflow the fixed-height cards.
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private static let cardHeight: CGFloat = 248
    @State private var page = 0

    private func bannerPage<Card: View>(_ card: Card) -> some View {
        card
            .frame(height: Self.cardHeight)
            .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: - BannerWelcome.dc.html

    private var welcomeCard: some View {
        ZStack(alignment: .leading) {
            brandGreen
            Image("HelpdeskMark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.white.opacity(0.16))
                .frame(width: 250, height: 248)
                .offset(x: 110, y: -34)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 0) {
                Text("Welcome to Helpdesk")
                    .font(AppFonts.manropeFixed(size: 12, relativeTo: .caption, weight: .bold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(.white)

                Text("Your community is here.")
                    .font(AppFonts.manropeFixed(size: 25, relativeTo: .title2, weight: .heavy))
                    .tracking(-0.5)
                    .foregroundStyle(.white)
                    .lineSpacing(2)
                    .padding(.top, 8)
                    .frame(maxWidth: 240, alignment: .leading)

                Text("Ask for what you need, or offer what you can.")
                    .font(AppFonts.manropeFixed(size: 14, relativeTo: .subheadline, weight: .medium))
                    .foregroundStyle(.white)
                    .lineSpacing(2)
                    .padding(.top, 6)
                    .frame(maxWidth: 230, alignment: .leading)

                Spacer(minLength: 0)

                Button(action: onCreatePost) {
                    HStack(spacing: 8) {
                        Text("Make your first post")
                            .font(AppFonts.manropeFixed(size: 15, relativeTo: .subheadline, weight: .bold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(deepGreen)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(Color.white)
                    .clipShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plainTap)
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 2)
    }

    // MARK: - BannerAskOffer.dc.html

    private var askOfferCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("What do you need today?")
                    .font(AppFonts.manropeFixed(size: 20, relativeTo: .title3, weight: .heavy))
                    .tracking(-0.4)
                    .foregroundStyle(ink)

                Text("Reach out to your neighbours in one tap.")
                    .font(AppFonts.manropeFixed(size: 13, relativeTo: .caption, weight: .medium))
                    .foregroundStyle(label)
            }
            .padding(.horizontal, 4)

            HStack(spacing: 10) {
                actionTile(
                    title: "Ask",
                    subtitle: "Need a room, a ride or a tip?",
                    icon: "hand.raised",
                    iconColor: askIcon,
                    iconBg: askIconBg
                ) {
                    onCreatePost()
                }

                actionTile(
                    title: "Offer",
                    subtitle: "Sell, share, lend or help out.",
                    icon: "hand.raised.fingers.spread",
                    iconColor: offerIcon,
                    iconBg: offerIconBg
                ) {
                    onCreatePost()
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.top, 20)
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(askBg)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 2)
    }

    private func actionTile(
        title: String,
        subtitle: String,
        icon: String,
        iconColor: Color,
        iconBg: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 34, height: 34)
                    .background(iconBg)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppFonts.manropeFixed(size: 16, relativeTo: .body, weight: .heavy))
                        .foregroundStyle(ink)
                    Text(subtitle)
                        .font(AppFonts.manropeFixed(size: 12, relativeTo: .caption, weight: .medium))
                        .foregroundStyle(muted)
                        .lineSpacing(1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Theme.textPrimary.opacity(0.06), radius: 1, y: 1)
        }
        .buttonStyle(.plainTap)
    }

    // MARK: - BannerGroups.dc.html

    private var groupsCard: some View {
        ZStack(alignment: .leading) {
            groupsBg
            Image("HelpdeskMark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(brandGreen.opacity(0.35))
                .frame(width: 230, height: 228)
                .offset(x: 40, y: 60)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 0) {
                Text("Join groups near you")
                    .font(AppFonts.manropeFixed(size: 23, relativeTo: .title3, weight: .heavy))
                    .tracking(-0.5)
                    .foregroundStyle(.white)

                Text("Housing, buy & sell, jobs and more, all in your area.")
                    .font(AppFonts.manropeFixed(size: 14, relativeTo: .subheadline, weight: .medium))
                    .foregroundStyle(groupsSub)
                    .lineSpacing(2)
                    .padding(.top, 6)
                    .frame(maxWidth: 290, alignment: .leading)

                HStack(spacing: 8) {
                    groupChip(icon: "house", title: "Housing")
                    groupChip(icon: "bag", title: "Buy & Sell")
                    groupChip(icon: "briefcase", title: "Jobs")
                }
                .padding(.top, 14)

                Spacer(minLength: 0)

                Button(action: onExploreGroups) {
                    HStack(spacing: 8) {
                        Text("Explore groups")
                            .font(AppFonts.manropeFixed(size: 15, relativeTo: .subheadline, weight: .bold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(brandGreen)
                    .clipShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plainTap)
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 2)
    }

    private func groupChip(icon: String, title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
            Text(title)
                .font(AppFonts.manropeFixed(size: 13, relativeTo: .caption, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(Color.white.opacity(0.12))
        .clipShape(Capsule(style: .continuous))
    }
}
