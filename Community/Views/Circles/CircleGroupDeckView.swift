//
//  CircleGroupDeckView.swift
//  Helpdecks
//
//  Help cards deck for a single circle; pushed from CircleFeedView (system back button).
//

import SwiftUI

struct CircleGroupDeckView: View {
    let circle: Circle
    @StateObject private var helpCardService = HelpCardService()
    @State private var deckCards: [HelpCard] = []
    @State private var isDeckLoading = true
    @State private var deckCurrentIndex = 0

    var body: some View {
        Group {
            if isDeckLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if deckCards.isEmpty {
                emptyDeckState
            } else if deckCurrentIndex >= deckCards.count {
                allCaughtUpState
            } else {
                deckSwipeContent(card: deckCards[deckCurrentIndex])
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .brandedNavigationTitle(circle.name)
        .refreshable {
            await loadDeckCards()
        }
        .task {
            await loadDeckCards()
        }
        .transparentNavigationBar()
    }

    @ViewBuilder
    private func deckSwipeContent(card: HelpCard) -> some View {
        let skill = HelpCardSkill(rawValue: card.skill) ?? .other
        VStack(spacing: 20) {
            HStack(spacing: 6) {
                ForEach(0..<min(deckCards.count, 10), id: \.self) { i in
                    SwiftUI.Circle()
                        .fill(i == deckCurrentIndex ? Color.blue : Color(.systemGray4))
                        .frame(width: 8, height: 8)
                }
                if deckCards.count > 10 {
                    Text("+\(deckCards.count - 10)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal)

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label(skill.rawValue, systemImage: skill.icon)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.blue.opacity(0.12))
                        .foregroundColor(.blue)
                        .cornerRadius(8)

                    if card.urgency == HelpCardUrgency.urgent.rawValue {
                        Label("Urgent", systemImage: "flame.fill")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.red.opacity(0.12))
                            .foregroundColor(.red)
                            .cornerRadius(8)
                    }

                    Spacer()
                }

                Text(card.title)
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)

                Text(card.cardDescription)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)

                Spacer()

                HStack(spacing: 10) {
                    deckAuthorAvatar(card: card)
                        .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.authorHandle)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        if let locName = card.locationName {
                            Text(locName)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    Text(card.timestamp, style: .relative)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 320)
            .background(Theme.surface)
            .cornerRadius(20)
            .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
            .padding(.horizontal, 20)

            Spacer()

            HStack {
                Button {
                    deckGoBack()
                } label: {
                    Text("Back")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                }
                .disabled(deckCurrentIndex == 0)
                .opacity(deckCurrentIndex == 0 ? 0.4 : 1.0)

                Spacer()

                Button {
                    deckHelpAction(card: card)
                } label: {
                    Text("I can help!")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(Color.green)
                        .cornerRadius(24)
                }
            }
            .padding(.horizontal, 24)

            Button {
                deckSkipAction(card: card)
            } label: {
                Text("Skip")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.bottom, 24)
            .padding(.top, 8)
        }
        .padding(.top, 12)
    }

    @ViewBuilder
    private func deckAuthorAvatar(card: HelpCard) -> some View {
        Group {
            if let pic = card.authorProfilePic, !pic.isEmpty {
                AsyncImage(url: URL(string: pic)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "person.fill").resizable().scaledToFit().frame(width: 14, height: 14).foregroundColor(Color(.systemGray3))
                }
                .clipShape(SwiftUI.Circle())
            } else {
                Image(systemName: "person.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 14, height: 14)
                    .foregroundColor(Color(.systemGray3))
            }
        }
        .frame(width: 28, height: 28)
        .background(Color(.systemGray5))
        .clipShape(SwiftUI.Circle())
    }

    private var allCaughtUpState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 50))
                .foregroundColor(.green)
            Text("You're all caught up!")
                .font(.title3)
                .fontWeight(.medium)
            Text("You've seen all the cards.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Button("Start over") {
                deckCurrentIndex = 0
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .padding(.top, 8)
            Spacer()
        }
    }

    private func deckHelpAction(card: HelpCard) {
        Task {
            do {
                try await helpCardService.swipeRight(cardId: card.id)
            } catch {
                #if DEBUG
                print("[CircleGroupDeckView] swipeRight error: \(error)")
                #endif
            }
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            deckCurrentIndex += 1
        }
    }

    private func deckSkipAction(card: HelpCard) {
        Task {
            do {
                try await helpCardService.swipeLeft(cardId: card.id)
            } catch {
                #if DEBUG
                print("[CircleGroupDeckView] swipeLeft error: \(error)")
                #endif
            }
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            deckCurrentIndex += 1
        }
    }

    private func deckGoBack() {
        guard deckCurrentIndex > 0 else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            deckCurrentIndex -= 1
        }
    }

    private var emptyDeckState: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text("No help cards in this circle yet.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("Post a help card if you need assistance!")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private func loadDeckCards() async {
        isDeckLoading = true
        do {
            deckCards = try await helpCardService.fetchCircleCards(circleId: circle.id)
            deckCurrentIndex = 0
        } catch {
            #if DEBUG
            print("[CircleGroupDeckView] loadDeckCards error: \(error)")
            #endif
        }
        isDeckLoading = false
    }
}
