//
//  CirclesListView.swift
//  Helpdecks
//

import SwiftUI

struct CirclesListView: View {
    @StateObject private var circleService = CircleService()
    @State private var interestGroups: [Circle] = []
    @State private var locationGroups: [Circle] = []
    @State private var allLocationGroups: [Circle] = []
    @State private var isLoading = true
    @State private var searchText = ""
    private var popularGroups: [Circle] { interestGroups + locationGroups }
    private var filteredPopular: [Circle] { filterCircles(popularGroups) }

    private func filterCircles(_ circles: [Circle]) -> [Circle] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return circles }
        let query = searchText.lowercased()
        return circles.filter {
            $0.name.lowercased().contains(query) ||
            $0.category.lowercased().contains(query) ||
            ($0.country ?? "").lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search bar
                HStack(spacing: 10) {
                    Image("SearchIcon")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .foregroundColor(Color(.systemGray))

                    TextField("Search groups", text: $searchText)
                        .font(.system(size: 16))
                        .autocorrectionDisabled()
                }
                .padding(12)
                .background(Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color(.systemGray4), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if isLoading {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        } else {
                            // Popular Groups section (main content)
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Popular circles")
                                        .font(.subheadline)
                                        .fontWeight(.regular)
                                        .foregroundColor(.primary)

                                    Spacer()

                                    NavigationLink(destination: AllGroupsView(
                                        interestGroups: interestGroups,
                                        locationGroups: locationGroups
                                    )) {
                                        Text("View All")
                                            .font(.subheadline)
                                            .foregroundColor(.blue)
                                    }
                                }
                                .padding(.horizontal)

                                if filteredPopular.isEmpty && !searchText.isEmpty {
                                    noResultsView
                                } else {
                                    LazyVStack(spacing: 10) {
                                        ForEach(filteredPopular, id: \.id) { circle in
                                            NavigationLink(destination: CircleFeedView(circle: circle)) {
                                                CircleRowView(circle: circle, isPromoted: interestGroups.contains(where: { $0.id == circle.id }))
                                            }
                                            .buttonStyle(.plainTap)
                                        }
                                    }
                                    .padding(.horizontal)
                                }
                            }
                        }
                    }
                    .padding(.vertical)
                }
                .background(Theme.background)
            }
            .background(Theme.background)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await loadAll() }
            .task { await loadAll() }
            .transparentNavigationBar()
        }
    }

    private var noResultsView: some View {
        VStack(spacing: 12) {
            Image("SearchIcon")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)
                .foregroundColor(.secondary)
            Text("No groups match \"\(searchText)\"")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }

    private func loadAll() async {
        isLoading = true
        do {
            interestGroups = try await circleService.fetchInterestGroups()
            locationGroups = try await circleService.fetchLocationGroups(popularOnly: true)
            allLocationGroups = try await circleService.fetchLocationGroups(popularOnly: false)
        } catch {
            #if DEBUG
            print("[CirclesListView] loadAll error: \(error)")
            #endif
            interestGroups = []
            locationGroups = []
            allLocationGroups = []
        }
        isLoading = false
    }
}

// MARK: - All Groups View (View All destination)
struct AllGroupsView: View {
    let interestGroups: [Circle]
    let locationGroups: [Circle]

    @EnvironmentObject var joinedCirclesStore: JoinedCirclesStore
    @State private var isInterestExpanded = true
    @State private var isLocationExpanded = true
    @State private var searchText = ""

    private var filteredInterest: [Circle] { filterCircles(interestGroups) }
    private var filteredLocation: [Circle] { filterCircles(locationGroups) }

    private var featuredCircle: Circle? {
        interestGroups
            .filter { $0.isPromoted || !$0.circleDescription.isEmpty }
            .max(by: { $0.followerCount < $1.followerCount })
            ?? interestGroups.first
    }

    private func filterCircles(_ circles: [Circle]) -> [Circle] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return circles }
        let query = searchText.lowercased()
        return circles.filter {
            $0.name.lowercased().contains(query) ||
            $0.category.lowercased().contains(query) ||
            ($0.country ?? "").lowercased().contains(query)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                ExploreGroupsSearchBar(text: $searchText)

                ExploreCollapsibleSection(title: "Interests", isExpanded: $isInterestExpanded) {
                    LazyVGrid(columns: [
                        GridItem(.flexible(), spacing: 14),
                        GridItem(.flexible(), spacing: 14),
                    ], spacing: 14) {
                        ForEach(filteredInterest, id: \.id) { circle in
                            NavigationLink(destination: CircleFeedView(circle: circle)) {
                                ExploreInterestSquareCell(circle: circle)
                            }
                            .buttonStyle(.plainTap)
                        }
                    }
                }

                if let featured = featuredCircle {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Top Communities for You")
                            .font(AppFonts.manrope(.title3, weight: .bold))
                            .foregroundStyle(.primary)

                        NavigationLink(destination: CircleFeedView(circle: featured)) {
                            ExploreFeaturedCommunityCard(circle: featured)
                        }
                        .buttonStyle(.plainTap)
                    }
                }

                ExploreCollapsibleSection(title: "Countries", isExpanded: $isLocationExpanded) {
                    LazyVStack(spacing: 12) {
                        ForEach(filteredLocation, id: \.id) { circle in
                            ExploreCountryRowCell(
                                circle: circle,
                                isJoined: joinedCirclesStore.isJoined(circle.id),
                                onJoinTap: {
                                    let joining = !joinedCirclesStore.isJoined(circle.id)
                                    joinedCirclesStore.toggle(circle.id)
                                    circle.followerCount = max(0, circle.followerCount + (joining ? 1 : -1))
                                }
                            )
                        }
                    }
                }

            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
        }
        .background(Constants.UI.feedNavBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .transparentNavigationBar()
    }
}

// MARK: - Search All Sheet
struct SearchAllGroupsSheet: View {
    let groups: [Circle]
    @Binding var searchText: String
    let onSelect: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var filteredGroups: [Circle] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return groups }
        let query = searchText.lowercased()
        return groups.filter {
            $0.name.lowercased().contains(query) ||
            $0.category.lowercased().contains(query) ||
            ($0.country ?? "").lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Search all groups", text: $searchText)
                    .font(.system(size: 16))
                    .padding(12)
                    .background(Theme.surfaceRaised)
                    .cornerRadius(10)
                    .padding(.horizontal)
                    .padding(.vertical, 12)

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredGroups, id: \.id) { circle in
                            NavigationLink(destination: CircleFeedView(circle: circle)) {
                                CircleRowView(circle: circle, isPromoted: false)
                            }
                            .buttonStyle(.plainTap)
                            .simultaneousGesture(TapGesture().onEnded { onSelect(); dismiss() })
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .manropeNavigationTitle("All Groups")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .transparentNavigationBar()
        }
    }
}

// MARK: - Circle Row
struct CircleRowView: View {
    let circle: Circle
    let isPromoted: Bool

    private var categoryColor: Color {
        switch circle.category.lowercased() {
        case "tech": return .blue
        case "medical": return .red
        case "legal": return .orange
        case "business": return .indigo
        case "classified": return Color(red: 0.18, green: 0.58, blue: 0.38)
        case "education": return Color(red: 0.12, green: 0.58, blue: 0.62)
        case "promotions": return Color(red: 0.78, green: 0.32, blue: 0.58)
        default: return .gray
        }
    }

    private var isLocationGroup: Bool {
        circle.groupType == "location" && circle.country != nil
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isLocationGroup ? "mappin.circle.fill" : circle.iconName)
                .font(.title2)
                .foregroundColor(isLocationGroup ? .blue : (isPromoted ? categoryColor : .blue))
                .frame(width: 48, height: 48)
                .background((isLocationGroup ? Color.blue : (isPromoted ? categoryColor : .blue)).opacity(0.12))
                .cornerRadius(12)

            VStack(alignment: .leading, spacing: 3) {
                Text(circle.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                if let country = circle.country, !country.isEmpty {
                    Text("\(country)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text(formattedFollowers(circle.followerCount))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(14)
        .background(Theme.surface)
        .cornerRadius(12)
    }

    private func formattedFollowers(_ count: Int) -> String {
        ExploreGroupFormatting.followers(count)
    }
}
