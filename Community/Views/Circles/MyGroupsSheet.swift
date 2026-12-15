//
//  MyGroupsSheet.swift
//  Helpdecks
//
//  Circles tab: Topics / Places / My circles (matches Circles HTML).
//

import SwiftUI
import HelpDeskFonts

private enum CirclesTab: String, CaseIterable, Identifiable {
    case mine = "My circles"
    case places = "Places"
    case topics = "Topics"
    var id: String { rawValue }
}

struct GroupsPanel: View {
    var onDone: () -> Void = {}
    @Binding var tabBarCollapsed: Bool

    @EnvironmentObject private var joinedCirclesStore: JoinedCirclesStore
    @EnvironmentObject private var savedPostsService: SavedPostsService
    @EnvironmentObject private var messageRequestService: MessageRequestService
    @EnvironmentObject private var locationService: LocationService
    @StateObject private var circleService = CircleService()
    @StateObject private var postService = PostService()

    @State private var yourGroups: [Circle] = []
    @State private var interestGroups: [Circle] = []
    @State private var locationGroups: [Circle] = []
    @State private var savedPosts: [Post] = []
    @State private var isLoading = true
    @State private var isLoadingSaved = true
    @State private var searchText = ""
    @State private var showSavedOnly = false
    @State private var selectedTab: CirclesTab = .topics
    @State private var showAllUSPlaces = false

    private let ink = Theme.textPrimary
    private let muted = Theme.textMuted
    private let mutedDark = Theme.textSecondary
    private let softFill = Theme.surfaceRaised
    private let border = Theme.hairline
    private let joinGreen = Color(red: 23 / 255, green: 138 / 255, blue: 71 / 255)
    private let joinedFill = Theme.surfaceRaised
    private let nearYouFill = Theme.greenTint
    private let placeChipFill = Theme.blueTint
    private let placeChipInk = Color(red: 30 / 255, green: 78 / 255, blue: 134 / 255)

    private var visibleSavedPosts: [Post] {
        savedPosts.filter { savedPostsService.isSaved($0.id) }
    }

    private func filtered(_ circles: [Circle]) -> [Circle] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return circles }
        return circles.filter {
            $0.name.lowercased().contains(query)
                || $0.category.lowercased().contains(query)
                || ($0.country ?? "").lowercased().contains(query)
        }
    }

    private var countryCircles: [Circle] {
        filtered(locationGroups.filter(\.isCountryLevelGroup))
    }

    private var usPlaceCircles: [Circle] {
        let all = locationGroups.filter {
            !$0.isCountryLevelGroup && ($0.country == "US" || $0.country == "United States")
        }
        let ordered = all.sorted { lhs, rhs in
            let lp = PredefinedGroups.usPopularStates.contains(lhs.name)
            let rp = PredefinedGroups.usPopularStates.contains(rhs.name)
            if lp != rp { return lp && !rp }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        let list = showAllUSPlaces ? ordered : Array(ordered.prefix(10))
        return filtered(list)
    }

    /// The person's own state / city / country circle, from their real location.
    private var nearYouMatch: NearYou.Match? {
        NearYou.match(
            in: locationGroups,
            city: locationService.placeCity,
            region: locationService.placeRegion,
            countryCode: locationService.placeCountryCode
        )
    }

    private var nearYouCircle: Circle? { nearYouMatch?.circle }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if showSavedOnly {
                        savedPostsSection
                    } else {
                        searchField
                        tabPicker
                        tabContent
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .hideTabBarOnScroll($tabBarCollapsed)
            .background(Theme.surface)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                stickyChrome
            }
        }
        .task { await loadSavedPosts() }
        .task { await loadGroups() }
        .task { locationService.startLocationUpdates() }
        .onChange(of: locationService.placeRegion) { _, _ in rebuildYourGroups() }
        .onChange(of: joinedCirclesStore.joinedCircleIds) { _, _ in
            rebuildYourGroups()
        }
        .onChange(of: savedPostsService.savedPostIds) { _, newIds in
            savedPosts.removeAll { !newIds.contains($0.id) }
            let loaded = Set(savedPosts.map(\.id))
            let missing = newIds.subtracting(loaded)
            guard !missing.isEmpty else { return }
            Task { await loadSavedPosts(ids: Array(missing), replacing: false) }
        }
        .sheet(isPresented: $showAllUSPlaces) {
            NavigationStack {
                List {
                    ForEach(filtered(locationGroups.filter {
                        !$0.isCountryLevelGroup && ($0.country == "US" || $0.country == "United States")
                    })) { circle in
                        CirclesPlaceRow(
                            circle: circle,
                            subtitle: placeSubtitle(for: circle),
                            isJoined: joinedCirclesStore.isJoined(circle.id),
                            onToggleJoin: { toggleJoin(circle) }
                        )
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .navigationTitle("Cities & states")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { showAllUSPlaces = false }
                    }
                }
            }
        }
    }

    // MARK: - Chrome

    private var stickyChrome: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Circles")
                .font(.manropeScaled(baseSize: 30, relativeTo: .largeTitle, weight: .heavy))
                .foregroundStyle(ink)
                .tracking(-0.6)

            Spacer(minLength: 8)

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
                    showSavedOnly.toggle()
                }
            } label: {
                Image(showSavedOnly ? "IconBookmarkFill" : "IconBookmark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .foregroundStyle(showSavedOnly ? joinGreen : ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel(showSavedOnly ? "Show circles" : "Show saved posts")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Theme.background.ignoresSafeArea(edges: .top))
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(muted)
            TextField("Search places and topics", text: $searchText)
                .font(.manropeScaled(baseSize: 15, relativeTo: .subheadline, weight: .medium))
                .foregroundStyle(ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color(.systemGray3))
                }
                .buttonStyle(.plainTap)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(softFill)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var tabPicker: some View {
        HStack(spacing: 4) {
            ForEach(CirclesTab.allCases) { tab in
                let selected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: selected ? .bold : .semibold))
                        .foregroundStyle(selected ? ink : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(Theme.surface)
                                    .shadow(color: ink.opacity(0.12), radius: 3, y: 1)
                            }
                        }
                }
                .buttonStyle(.plainTap)
            }
        }
        .padding(4)
        .background(softFill)
        .clipShape(Capsule())
    }

    @ViewBuilder
    private var tabContent: some View {
        if isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
        } else {
            switch selectedTab {
            case .topics:
                topicsContent
            case .places:
                placesContent
            case .mine:
                myCirclesContent
            }
        }
    }

    // MARK: - Topics

    private var topicsContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Browse by topic")
                .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                .foregroundStyle(ink)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(filtered(interestGroups)) { circle in
                    NavigationLink(destination: CircleFeedView(circle: circle)) {
                        CirclesTopicCard(
                            circle: circle,
                            isJoined: joinedCirclesStore.isJoined(circle.id),
                            memberLabel: topicMemberLabel(for: circle)
                        )
                    }
                    .buttonStyle(.plainTap)
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                        toggleJoin(circle)
                    })
                    .contextMenu {
                        Button(joinedCirclesStore.isJoined(circle.id) ? "Leave" : "Join") {
                            toggleJoin(circle)
                        }
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    private func topicMemberLabel(for circle: Circle) -> String {
        // New catalog topics always show "New"; Medical / Legal / Business keep real counts.
        if PredefinedGroups.newTopicIds.contains(circle.id) {
            return "New"
        }
        return ExploreGroupFormatting.followers(circle.followerCount, fallbackName: circle.name)
    }

    // MARK: - Places

    private var placesContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let match = nearYouMatch {
                let near = match.circle
                VStack(alignment: .leading, spacing: 10) {
                    Text("Near you")
                        .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                        .foregroundStyle(ink)

                    HStack(spacing: 12) {
                        NavigationLink(destination: CircleFeedView(circle: near)) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Theme.surface)
                                    Image(systemName: "location.fill")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(joinGreen)
                                }
                                .frame(width: 44, height: 44)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(match.title)
                                        .font(.manropeScaled(baseSize: 16, relativeTo: .body, weight: .bold))
                                        .foregroundStyle(ink)
                                    Text("Near you · \(ExploreGroupFormatting.followers(near.followerCount, fallbackName: near.name))")
                                        .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .medium))
                                        .foregroundStyle(mutedDark)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plainTap)

                        CirclesJoinChip(
                            isJoined: joinedCirclesStore.isJoined(near.id),
                            onToggle: { toggleJoin(near) }
                        )
                    }
                    .padding(14)
                    .background(nearYouFill)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            } else {
                nearYouPrompt
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Countries")
                    .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                    .foregroundStyle(ink)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(countryCircles) { circle in
                            NavigationLink(destination: CircleFeedView(circle: circle)) {
                                VStack(spacing: 6) {
                                    CirclesFlagBadge(circle: circle, size: 52, cornerRadius: 26, letterSize: 13)
                                    Text(countryShortLabel(circle))
                                        .font(.manropeScaled(baseSize: 12, relativeTo: .caption, weight: .semibold))
                                        .foregroundStyle(mutedDark)
                                        .lineLimit(1)
                                }
                                .frame(width: 56)
                            }
                            .buttonStyle(.plainTap)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Cities & states in the US")
                        .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                        .foregroundStyle(ink)
                    Spacer()
                    Button("See all") { showAllUSPlaces = true }
                        .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .bold))
                        .foregroundStyle(joinGreen)
                        .buttonStyle(.plainTap)
                }
                .padding(.bottom, 4)

                ForEach(usPlaceCircles) { circle in
                    CirclesPlaceRow(
                        circle: circle,
                        subtitle: placeSubtitle(for: circle),
                        isJoined: joinedCirclesStore.isJoined(circle.id),
                        onToggleJoin: { toggleJoin(circle) }
                    )
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(joinedFill)
                            .frame(height: 1)
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    /// Shown when we don't know where the person is yet.
    private var nearYouPrompt: some View {
        let status = locationService.authorizationStatus
        let denied = status == .denied || status == .restricted
        let waiting = status == .authorizedWhenInUse || status == .authorizedAlways
        return VStack(alignment: .leading, spacing: 10) {
            Text("Near you")
                .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                .foregroundStyle(ink)
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface)
                    Image(systemName: "location.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(joinGreen)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(waiting ? "Finding circles near you…" : "Find your local circle")
                        .font(.manropeScaled(baseSize: 15, relativeTo: .body, weight: .bold))
                        .foregroundStyle(ink)
                    Text(denied ? "Turn on location for HelpDesk in Settings." : (waiting ? "This takes a moment." : "Allow location to see your area."))
                        .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .medium))
                        .foregroundStyle(mutedDark)
                }
                Spacer(minLength: 0)
                if waiting {
                    ProgressView()
                } else {
                    Button(denied ? "Settings" : "Allow") {
                        if denied {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        } else {
                            locationService.requestLocationPermission()
                        }
                    }
                    .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(Color.white, in: Capsule())
                    .buttonStyle(.plainTap)
                }
            }
            .padding(14)
            .background(nearYouFill)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    // MARK: - My circles

    private var myCirclesContent: some View {
        let circles = filtered(yourGroups)
        return VStack(alignment: .leading, spacing: 0) {
            Text("Your circles · \(circles.count)")
                .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                .foregroundStyle(ink)
                .padding(.bottom, 4)

            if circles.isEmpty {
                Text("Join a place or topic to see it here.")
                    .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .medium))
                    .foregroundStyle(muted)
                    .padding(.vertical, 20)
            } else {
                ForEach(circles) { circle in
                    CirclesMineRow(
                        circle: circle,
                        isNearYou: circle.id == nearYouCircle?.id,
                        isJoined: joinedCirclesStore.isJoined(circle.id),
                        onToggleJoin: { toggleJoin(circle) }
                    )
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(joinedFill)
                            .frame(height: 1)
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Saved

    private var savedPostsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Saved Posts")
                .font(.manropeScaled(baseSize: 14, relativeTo: .subheadline, weight: .heavy))
                .foregroundStyle(ink)

            if isLoadingSaved {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else if visibleSavedPosts.isEmpty {
                Text("Posts you save will show up here.")
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(visibleSavedPosts, id: \.id) { post in
                        PostCardView(
                            post: post,
                            onOfferHelp: { Task {
                                do {
                                    try await messageRequestService.submitOfferToHelp(post: post)
                                } catch {
                                    #if DEBUG
                                    print("[GroupsPanel] submitOfferToHelp: \(error)")
                                    #endif
                                }
                            } },
                            onDeleted: { savedPosts.removeAll { $0.id == post.id } }
                        )
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func toggleJoin(_ circle: Circle) {
        let joining = !joinedCirclesStore.isJoined(circle.id)
        joinedCirclesStore.toggle(circle.id)
        circle.followerCount = max(0, circle.followerCount + (joining ? 1 : -1))
        rebuildYourGroups()
    }

    private func rebuildYourGroups() {
        let catalog = interestGroups + locationGroups
        var seen = Set<String>()
        var merged: [Circle] = []
        for circle in catalog where joinedCirclesStore.isJoined(circle.id) {
            if seen.insert(circle.id).inserted {
                merged.append(circle)
            }
        }
        // Prefer near-you first if joined.
        if let near = nearYouCircle, joinedCirclesStore.isJoined(near.id) {
            merged.removeAll { $0.id == near.id }
            merged.insert(near, at: 0)
        }
        yourGroups = merged
    }

    private func countryShortLabel(_ circle: Circle) -> String {
        switch circle.id {
        case "circle_country_us": return "USA"
        case "circle_country_in": return "India"
        case "circle_country_pk": return "Pakistan"
        case "circle_country_sa": return "Saudi"
        case "circle_country_ae": return "UAE"
        case "circle_country_ca": return "Canada"
        default: return circle.name
        }
    }

    private func placeSubtitle(for circle: Circle) -> String {
        let kind = circle.region != nil ? "State" : "City"
        let members = ExploreGroupFormatting.followers(circle.followerCount, fallbackName: circle.name)
        if members.isEmpty {
            return kind
        }
        return "\(kind) · \(members)"
    }

    // MARK: - Data

    private func loadSavedPosts(ids: [String]? = nil, replacing: Bool = true) async {
        if replacing { isLoadingSaved = true }
        defer { if replacing { isLoadingSaved = false } }

        let fetchIds = ids ?? Array(savedPostsService.savedPostIds)
        guard !fetchIds.isEmpty else {
            if replacing { savedPosts = [] }
            return
        }

        do {
            let fetched = try await postService.fetchPosts(ids: fetchIds)
            if replacing {
                savedPosts = fetched
            } else {
                let existing = Set(savedPosts.map(\.id))
                savedPosts.append(contentsOf: fetched.filter { !existing.contains($0.id) })
                savedPosts.sort { $0.timestamp > $1.timestamp }
            }
        } catch {
            #if DEBUG
            print("[GroupsPanel] loadSavedPosts error: \(error)")
            #endif
        }
    }

    private func loadGroups() async {
        isLoading = true
        defer { isLoading = false }

        var interest: [Circle] = []
        var location: [Circle] = []
        do {
            let remoteInterest = try await circleService.fetchInterestGroups()
            let remoteLocation = try await circleService.fetchLocationGroups(popularOnly: false)
            interest = PredefinedGroups.resolvedInterestGroups(remote: remoteInterest)
            location = PredefinedGroups.resolvedLocationGroups(remote: remoteLocation, popularOnly: false)
        } catch {
            #if DEBUG
            print("[GroupsPanel] catalog fetch error: \(error)")
            #endif
            interest = PredefinedGroups.resolvedInterestGroups(remote: [])
            location = PredefinedGroups.resolvedLocationGroups(remote: [], popularOnly: false)
        }
        interestGroups = interest
        locationGroups = location

        var seen = Set<String>()
        var merged: [Circle] = []
        for circle in (interest + location) where joinedCirclesStore.isJoined(circle.id) {
            if seen.insert(circle.id).inserted {
                merged.append(circle)
            }
        }

        do {
            let memberCircles = try await circleService.fetchMyCircles()
            for circle in memberCircles where seen.insert(circle.id).inserted {
                merged.append(circle)
            }
        } catch {
            #if DEBUG
            print("[GroupsPanel] fetchMyCircles error: \(error)")
            #endif
        }

        if let near = nearYouCircle, joinedCirclesStore.isJoined(near.id) {
            merged.removeAll { $0.id == near.id }
            merged.insert(near, at: 0)
        }
        yourGroups = merged
    }
}

// MARK: - Topic card

private struct CirclesTopicCard: View {
    let circle: Circle
    let isJoined: Bool
    let memberLabel: String

    private var style: CirclesTopicStyle {
        CirclesTopicStyle.style(for: circle.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(style.background)
                    Image(systemName: circle.iconName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(style.ink)
                }
                .frame(width: 34, height: 34)

                Spacer(minLength: 0)

                if isJoined {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(Color(red: 23 / 255, green: 138 / 255, blue: 71 / 255), in: SwiftUI.Circle())
                }
            }

            Spacer(minLength: 12)

            VStack(alignment: .leading, spacing: 3) {
                Text(circle.name)
                    .font(.manropeScaled(baseSize: 15, relativeTo: .subheadline, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(memberLabel)
                    .font(.manropeScaled(baseSize: 12, relativeTo: .caption, weight: .medium))
                    .foregroundStyle(Theme.textMuted)
                    .lineLimit(1)
            }
        }
        // Comfortable inner padding; the card grows with text size instead of clipping.
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CirclesTopicStyle {
    let background: Color
    let ink: Color

    static func style(for id: String) -> CirclesTopicStyle {
        switch id {
        case "circle_housing":
            return .init(background: Color(hex: 0xE6F0FA), ink: Color(hex: 0x1E4E86))
        case "circle_classified":
            return .init(background: Color(hex: 0xFFF1DC), ink: Color(hex: 0x8A4200))
        case "circle_jobs":
            return .init(background: Color(hex: 0xEDE9FE), ink: Color(hex: 0x5B3CC4))
        case "circle_food":
            return .init(background: Color(hex: 0xFDE8E4), ink: Color(hex: 0xA3341F))
        case "circle_services":
            return .init(background: Color(hex: 0xE8EEF4), ink: Color(hex: 0x334E68))
        case "circle_medical":
            return .init(background: Color(hex: 0xDDF4E6), ink: Color(hex: 0x11703A))
        case "circle_legal":
            return .init(background: Color(hex: 0xEEF2F0), ink: Color(hex: 0x3B4A42))
        case "circle_business":
            return .init(background: Color(hex: 0xE6F0FA), ink: Color(hex: 0x1E4E86))
        case "circle_events":
            return .init(background: Color(hex: 0xFCE7F3), ink: Color(hex: 0x9D2468))
        case "circle_charity":
            return .init(background: Color(hex: 0xDDF4E6), ink: Color(hex: 0x11703A))
        default:
            return .init(background: Color(hex: 0xEEF2F0), ink: Color(hex: 0x3B4A42))
        }
    }
}

// MARK: - Place / mine rows

private struct CirclesPlaceRow: View {
    let circle: Circle
    let subtitle: String
    let isJoined: Bool
    let onToggleJoin: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(destination: CircleFeedView(circle: circle)) {
                HStack(spacing: 12) {
                    CirclesFlagBadge(circle: circle, size: 44, cornerRadius: 22, letterSize: 13)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(circle.name)
                            .font(.manropeScaled(baseSize: 16, relativeTo: .body, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .medium))
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)

            CirclesJoinChip(isJoined: isJoined, onToggle: onToggleJoin)
        }
        .padding(.vertical, 10)
    }
}

private struct CirclesMineRow: View {
    let circle: Circle
    var isNearYou: Bool = false
    let isJoined: Bool
    let onToggleJoin: () -> Void

    private var isPlace: Bool {
        circle.groupType == "location"
    }

    private var subtitle: String {
        if isNearYou { return "Near you" }
        if circle.isCountryLevelGroup { return "Countrywide" }
        if isPlace {
            return circle.region != nil ? "State" : "City"
        }
        if PredefinedGroups.newTopicIds.contains(circle.id) {
            return "New"
        }
        return ExploreGroupFormatting.followers(circle.followerCount, fallbackName: circle.name)
    }

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(destination: CircleFeedView(circle: circle)) {
                HStack(spacing: 12) {
                    leadingIcon

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(displayName)
                                .font(.manropeScaled(baseSize: 16, relativeTo: .body, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(isPlace ? "Place" : "Topic")
                                .font(.manropeScaled(baseSize: 11, relativeTo: .caption2, weight: .bold))
                                .foregroundStyle(isPlace ? Color(hex: 0x1E4E86) : CirclesTopicStyle.style(for: circle.id).ink)
                                .padding(.horizontal, 7)
                                .frame(height: 20)
                                .background(
                                    (isPlace ? Color(hex: 0xE6F0FA) : CirclesTopicStyle.style(for: circle.id).background),
                                    in: Capsule()
                                )
                        }
                        Text(subtitle)
                            .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .medium))
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)

            CirclesJoinChip(isJoined: isJoined, onToggle: onToggleJoin)
        }
        .padding(.vertical, 10)
    }

    private var displayName: String { circle.name }

    @ViewBuilder
    private var leadingIcon: some View {
        if isPlace {
            if isNearYou {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(hex: 0xE9F7EF))
                    Image(systemName: "location.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x178A47))
                }
                .frame(width: 44, height: 44)
            } else {
                CirclesFlagBadge(circle: circle, size: 44, cornerRadius: 22, letterSize: 13)
            }
        } else {
            let style = CirclesTopicStyle.style(for: circle.id)
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(style.background)
                Image(systemName: circle.iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(style.ink)
            }
            .frame(width: 44, height: 44)
        }
    }
}

private struct CirclesJoinChip: View {
    let isJoined: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            if isJoined {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                    Text("Joined")
                        .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .semibold))
                }
                .foregroundStyle(Color(hex: 0x3B4A42))
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(Color(hex: 0xEEF2F0), in: Capsule())
            } else {
                Text("Join")
                    .font(.manropeScaled(baseSize: 13, relativeTo: .caption, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background(Color(hex: 0x178A47), in: Capsule())
            }
        }
        .buttonStyle(.plainTap)
    }
}

private struct CirclesFlagBadge: View {
    let circle: Circle
    let size: CGFloat
    let cornerRadius: CGFloat
    let letterSize: CGFloat

    private var isoCode: String {
        CountryFlagEmoji.isoAlpha2(from: circle.country)
    }

    private var letterFallback: String {
        switch circle.id {
        case "circle_country_us": return "US"
        case "circle_country_in": return "IN"
        case "circle_country_pk": return "PK"
        case "circle_country_sa": return "SA"
        case "circle_country_ae": return "AE"
        case "circle_country_ca": return "CA"
        default:
            let parts = circle.name.split(separator: " ")
            if parts.count >= 2 {
                return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
            }
            return String(circle.name.prefix(2)).uppercased()
        }
    }

    private var fallbackColor: Color {
        switch circle.id {
        case "circle_country_us": return Color(hex: 0x1E4E86)
        case "circle_country_in": return Color(hex: 0xC2410C)
        case "circle_country_pk": return Color(hex: 0x11703A)
        case "circle_country_sa": return Color(hex: 0x0F5132)
        case "circle_country_ae": return Color(hex: 0x7F1D1D)
        case "circle_country_ca": return Color(hex: 0xB91C1C)
        default:
            return circle.country == "US" || circle.country == "United States"
                ? Color(hex: 0x1E4E86)
                : Color(hex: 0x3B4A42)
        }
    }

    var body: some View {
        Group {
            if let name = CountryFlagAsset.catalogImageName(isoAlpha2: isoCode), !isoCode.isEmpty {
                Image(name)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    fallbackColor
                    Text(letterFallback)
                        .font(.manropeScaled(baseSize: letterSize, relativeTo: .caption, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - Color helper

private extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
