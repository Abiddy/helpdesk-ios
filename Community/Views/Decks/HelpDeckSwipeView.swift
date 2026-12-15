//
//  HelpDeckSwipeView.swift
//  Helpdecks
//
//  Bumble-inspired HelpDeck: full-bleed card, keywords, swipe HELP / PASS.
//

import SwiftUI
import CoreLocation
import HelpDeskFonts

struct HelpDeckSwipeView: View {
    @Binding var hideMainTabBar: Bool
    @Binding var showCreateHelpCard: Bool
    @StateObject private var helpCardService = HelpCardService()
    @EnvironmentObject private var locationService: LocationService
    @EnvironmentObject private var moderationService: ModerationService
    @EnvironmentObject private var messageRequestService: MessageRequestService

    @State private var cards: [HelpCard] = []
    @State private var isLoading = true
    @State private var currentIndex = 0
    @State private var dragOffset: CGSize = .zero
    @State private var isAdvancingCard = false
    @State private var showRadiusFilter = false
    @State private var maxDistanceMiles: Double = HelpDeckSwipeView.loadRadiusFromDefaults()

    private let swipeThreshold: CGFloat = 110
    private let teal = Constants.UI.helpCardTeal
    private let brandGreen = Constants.UI.feedNavTitleGreen
    private let cream = Theme.surface
    private let ink = Theme.textPrimary

    private static let radiusDefaultsKey = "helpDeckRadiusMiles"

    private static func loadRadiusFromDefaults() -> Double {
        let v = UserDefaults.standard.double(forKey: radiusDefaultsKey)
        return v > 0 ? v : 25
    }

    private var filteredCards: [HelpCard] {
        cards.filter { card in
            return !moderationService.shouldHide(.helpCard, id: card.id, authorId: card.authorId)
        }
    }

    private var currentCard: HelpCard? {
        guard currentIndex < filteredCards.count else { return nil }
        return filteredCards[currentIndex]
    }

    private var nextCard: HelpCard? {
        guard currentIndex + 1 < filteredCards.count else { return nil }
        return filteredCards[currentIndex + 1]
    }

    private var helpOverlayOpacity: Double {
        Double(min(1, max(0, dragOffset.width / swipeThreshold)))
    }

    private var passOverlayOpacity: Double {
        Double(min(1, max(0, -dragOffset.width / swipeThreshold)))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                cream.ignoresSafeArea().allowsHitTesting(false)

                VStack(spacing: 0) {
                    if !showCreateHelpCard {
                        deckTopBar
                    }

                    GeometryReader { geometry in
                        ZStack {
                            if isLoading {
                                ProgressView()
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            } else if filteredCards.isEmpty {
                                emptyState
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            } else if currentIndex >= filteredCards.count {
                                allDoneState
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            } else {
                                cardStack(in: geometry.size)
                                    .padding(.horizontal, 14)
                                    .padding(.bottom, 10)
                                    .padding(.top, 4)
                            }
                        }
                    }
                }

                if showCreateHelpCard {
                    CreateHelpCardView(
                        isPresented: $showCreateHelpCard,
                        helpCardService: helpCardService,
                        circleId: nil
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(cream)
                    .transition(.opacity)
                    .zIndex(2)
                }
            }
            .animation(.easeInOut(duration: 0.28), value: showCreateHelpCard)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRadiusFilter) {
                HelpDeckDistanceFilterSheet(
                    maxDistanceMiles: $maxDistanceMiles,
                    onDone: {
                        UserDefaults.standard.set(maxDistanceMiles, forKey: Self.radiusDefaultsKey)
                        showRadiusFilter = false
                        currentIndex = 0
                        Task { await loadCards() }
                    }
                )
            }
            .task {
                locationService.startLocationUpdates()
                await loadCards()
            }
            .refreshable { await loadCards() }
            .onChange(of: showCreateHelpCard) { _, isShowing in
                hideMainTabBar = isShowing
                if !isShowing { Task { await loadCards() } }
            }
            .onAppear { hideMainTabBar = showCreateHelpCard }
        }
    }

    // MARK: - Top bar (HelpDeck + filter)

    private var deckTopBar: some View {
        HStack(spacing: 4) {
            Text("HelpDeck")
                .font(.manrope(.title2, weight: .bold))
                .foregroundStyle(ink)

            Spacer(minLength: 0)

            Button {
                showRadiusFilter = true
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ink.opacity(0.85))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Distance filter")

            Button {
                withAnimation(.easeInOut(duration: 0.28)) {
                    showCreateHelpCard = true
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(ink.opacity(0.9))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Create help card")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    // MARK: - Card stack

    @ViewBuilder
    private func cardStack(in size: CGSize) -> some View {
        ZStack {
            if let back = nextCard {
                helpCardView(card: back)
                    .scaleEffect(0.965)
                    .offset(y: 10)
                    .opacity(0.88)
                    .allowsHitTesting(false)
            }

            if let front = currentCard {
                helpCardView(card: front)
                    .id(front.id)
                    .offset(x: dragOffset.width, y: dragOffset.height * 0.08)
                    .rotationEffect(.degrees(Double(dragOffset.width / 28)))
                    .overlay {
                        swipeStamps
                            .allowsHitTesting(false)
                    }
                    // Full-card pan layer so swipes work on the body, not just edges.
                    .overlay {
                        Color.clear
                            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .gesture(cardDragGesture(for: front))
                    }
                    .overlay(alignment: .topTrailing) {
                        ModerationMenuButton(
                            target: ModerationTarget(
                                contentType: .helpCard,
                                contentId: front.id,
                                authorId: front.authorId,
                                authorName: front.authorHandle,
                                contentText: "\(front.title)\n\(front.cardDescription)"
                            )
                        ) {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.black.opacity(0.28))
                                .clipShape(SwiftUI.Circle())
                        }
                        .padding(12)
                    }
                    .zIndex(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func cardDragGesture(for card: HelpCard) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !isAdvancingCard else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isAdvancingCard else { return }
                let width = value.translation.width
                let velocity = value.predictedEndTranslation.width - width
                if width > swipeThreshold || (width > 55 && velocity > 180) {
                    performSwipeRight(card: card)
                } else if width < -swipeThreshold || (width < -55 && velocity < -180) {
                    performSwipeLeft(card: card)
                } else {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private var swipeStamps: some View {
        ZStack {
            // HELP
            Text("HELP")
                .font(.manrope(.largeTitle, weight: .black))
                .foregroundStyle(brandGreen)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(brandGreen, lineWidth: 4)
                )
                .rotationEffect(.degrees(-14))
                .opacity(helpOverlayOpacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(28)

            // PASS
            Text("PASS")
                .font(.manrope(.largeTitle, weight: .black))
                .foregroundStyle(Color.red.opacity(0.85))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.red.opacity(0.85), lineWidth: 4)
                )
                .rotationEffect(.degrees(14))
                .opacity(passOverlayOpacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(28)
        }
    }

    // MARK: - Card (Bumble-style)

    private func helpCardView(card: HelpCard) -> some View {
        // No ScrollView — vertical scroll was stealing horizontal swipes on the card body.
        VStack(alignment: .leading, spacing: 0) {
            hero(card: card)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    let kind = card.resolvedHelpKind
                    HStack(spacing: 6) {
                        Image(systemName: kind.iconSystemName)
                            .font(.system(size: 11, weight: .bold))
                        Text(kind.displayLabel)
                            .font(.manrope(.caption, weight: .bold))
                    }
                    .foregroundStyle(kind.badgeForegroundColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(kind.badgeBackgroundColor)
                    .overlay(
                        Capsule()
                            .stroke(kind.badgeBorderColor, lineWidth: 1)
                    )
                    .clipShape(Capsule())

                    Text(ContentFilter.masked(card.title))
                        .font(.manrope(.title3, weight: .bold))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if !card.displayKeywords.isEmpty {
                        FlowSkillLayout(spacing: 8) {
                            ForEach(card.displayKeywords, id: \.self) { tag in
                                HStack(spacing: 5) {
                                    Image(systemName: icon(for: tag))
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(tag)
                                        .font(.manrope(.caption, weight: .semibold))
                                }
                                .foregroundStyle(ink.opacity(0.85))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(Theme.surfaceRaised)
                                .clipShape(Capsule())
                            }
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surfaceRaised.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    Text(card.resolvedHelpKind == .give ? "About this offer" : "About this ask")
                        .font(.manrope(.subheadline, weight: .bold))
                        .foregroundStyle(ink)

                    Text(ContentFilter.masked(card.cardDescription))
                        .font(.manrope(.body))
                        .foregroundStyle(.secondary)
                        .lineLimit(6)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let locationLine = locationLine(for: card) {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 12, weight: .semibold))
                        Text(locationLine)
                            .font(.manrope(.caption, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .padding(.bottom, 12)
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 16, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func hero(card: HelpCard) -> some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let urlString = card.imageURL,
                   let url = URL(string: urlString),
                   !urlString.isEmpty {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            heroPlaceholder
                        }
                    }
                } else {
                    heroPlaceholder
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 340)
            .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.55)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    authorAvatar(card: card)
                        .frame(width: 36, height: 36)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.authorHandle)
                            .font(.manrope(.title3, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(card.timestamp.helpCardAgeDisplay()) ago")
                            .font(.manrope(.caption))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
            .padding(16)
            .allowsHitTesting(false)
        }
        .allowsHitTesting(false)
    }

    private var heroPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [teal, brandGreen.opacity(0.85)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "hand.wave.fill")
                .font(.system(size: 48, weight: .medium))
                .foregroundStyle(.white.opacity(0.35))
        }
    }

    @ViewBuilder
    private func authorAvatar(card: HelpCard) -> some View {
        if let pic = card.authorProfilePic, !pic.isEmpty {
            AsyncImage(url: URL(string: pic)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                initialsAvatar(for: card.authorName)
            }
            .clipShape(SwiftUI.Circle())
            .overlay(SwiftUI.Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
        } else {
            initialsAvatar(for: card.authorName)
        }
    }

    private func initialsAvatar(for name: String) -> some View {
        let initials = name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined()
        return ZStack {
            SwiftUI.Circle().fill(Color.white.opacity(0.22))
            Text(initials.isEmpty ? "?" : initials.uppercased())
                .font(.manrope(.caption, weight: .bold))
                .foregroundStyle(.white)
        }
    }

    private func icon(for tag: String) -> String {
        if let skill = HelpCardSkill.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(tag) == .orderedSame }) {
            return skill.icon
        }
        switch tag.lowercased() {
        case "urgent": return "bolt.fill"
        case "remote ok": return "wifi"
        case "in person": return "person.2.fill"
        case "tonight", "this week": return "calendar"
        case "advice": return "lightbulb.fill"
        default: return "tag.fill"
        }
    }

    private func locationLine(for card: HelpCard) -> String? {
        let place = card.locationName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let userLoc = locationService.currentLocation,
              let lat = card.latitude,
              let lng = card.longitude else {
            return place.isEmpty ? nil : place
        }
        let meters = userLoc.distance(from: CLLocation(latitude: lat, longitude: lng))
        let km = meters / 1000
        let distance = km < 10 ? String(format: "%.1fkm away", km) : String(format: "%.0fkm away", km)
        if place.isEmpty { return distance }
        return "\(place) · \(distance)"
    }

    // MARK: - Empty / done

    /// Custom empty-deck art: a fanned stack of help cards with the Helpdesk mark on top.
    private var emptyDeckIllustration: some View {
        let card = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return ZStack {
            // Soft brand glow
            SwiftUI.Circle()
                .fill(Theme.greenTint.opacity(0.55))
                .frame(width: 170, height: 170)
                .blur(radius: 18)

            // Back cards, fanned out
            card
                .fill(Theme.surfaceRaised)
                .overlay(card.strokeBorder(Theme.hairline, lineWidth: 1))
                .frame(width: 78, height: 104)
                .rotationEffect(.degrees(-14))
                .offset(x: -26, y: 6)
            card
                .fill(Theme.surfaceRaised)
                .overlay(card.strokeBorder(Theme.hairline, lineWidth: 1))
                .frame(width: 78, height: 104)
                .rotationEffect(.degrees(12))
                .offset(x: 26, y: 6)

            // Front card with the Helpdesk mark
            card
                .fill(Theme.surface)
                .overlay(card.strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1.2))
                .frame(width: 84, height: 112)
                .overlay(
                    VStack(spacing: 10) {
                        Image("HelpdeskMark")
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 38, height: 38)
                            .foregroundStyle(Theme.accent)
                        Capsule().fill(Theme.textMuted.opacity(0.35)).frame(width: 40, height: 4)
                        Capsule().fill(Theme.textMuted.opacity(0.22)).frame(width: 28, height: 4)
                    }
                )
                .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
        }
        .frame(width: 180, height: 150)
        .accessibilityHidden(true)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            emptyDeckIllustration
                .padding(.bottom, 10)
            Text("No help cards nearby")
                .font(.manrope(.title3, weight: .bold))
            Text("Widen the distance filter or check back later.")
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
    }

    private var allDoneState: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 42))
                .foregroundStyle(brandGreen)
            Text("You're all caught up")
                .font(.manrope(.title3, weight: .bold))
            Text("You’ve seen every open ask for now.")
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions

    private func performSwipeRight(card: HelpCard) {
        guard !isAdvancingCard else { return }
        Task {
            try? await helpCardService.swipeRight(cardId: card.id)
            do {
                try await messageRequestService.submitOfferToHelp(card: card)
            } catch {
                #if DEBUG
                print("[HelpDeckSwipeView] offer help: \(error)")
                #endif
            }
        }
        animateAdvance(direction: .right)
    }

    private func performSwipeLeft(card: HelpCard) {
        guard !isAdvancingCard else { return }
        Task {
            try? await helpCardService.swipeLeft(cardId: card.id)
        }
        animateAdvance(direction: .left)
    }

    private enum SwipeDirection { case left, right }

    private func animateAdvance(direction: SwipeDirection) {
        guard !isAdvancingCard else { return }
        isAdvancingCard = true
        let exitX: CGFloat = direction == .right ? 480 : -480
        withAnimation(.easeOut(duration: 0.28)) {
            dragOffset = CGSize(width: exitX, height: direction == .right ? -20 : 20)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            currentIndex += 1
            dragOffset = .zero
            isAdvancingCard = false
        }
    }

    private func loadCards() async {
        isLoading = true
        do {
            cards = try await helpCardService.fetchCardsForDeck(
                maxDistanceMiles: maxDistanceMiles,
                userLocation: locationService.currentLocation
            )
            currentIndex = 0
        } catch {
            #if DEBUG
            print("[HelpDeckSwipeView] loadCards error: \(error)")
            #endif
        }
        isLoading = false
    }
}

// MARK: - Distance filter sheet

struct HelpDeckDistanceFilterSheet: View {
    @Binding var maxDistanceMiles: Double
    var onDone: () -> Void

    private let brandGreen = Constants.UI.feedNavTitleGreen
    private let teal = Constants.UI.helpCardTeal

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                Button("Done", action: onDone)
                    .font(.manrope(.body, weight: .semibold))
                    .foregroundStyle(teal)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            Text("Distance")
                .font(.manrope(.title, weight: .bold))
                .foregroundStyle(.primary)
                .padding(.top, 8)

            VStack(alignment: .leading, spacing: 18) {
                Text("Show requests within")
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.secondary)

                Text("\(Int(maxDistanceMiles)) miles")
                    .font(.manrope(.largeTitle, weight: .bold))
                    .foregroundStyle(.primary)

                Slider(value: $maxDistanceMiles, in: 1...100, step: 1)
                    .tint(brandGreen)

                Text("Help cards use your current location to find people nearby.")
                    .font(.manrope(.caption))
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surfaceRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)

            Spacer(minLength: 0)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
