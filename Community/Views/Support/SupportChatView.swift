//
//  SupportChatView.swift
//  Helpdecks
//
//  "HelpDesk Support": quick answers from the question bank first, then
//  "Talk to a person" sends the conversation to the team (admin portal).
//

import SwiftUI
import HelpDeskFonts

struct SupportChatView: View {
    @EnvironmentObject private var support: SupportService
    @EnvironmentObject private var authViewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.hideMainTabBar) private var hideMainTabBar
    @FocusState private var composerFocused: Bool

    /// Quick-answer steps from this visit (not saved; only real messages go to the team).
    private enum LocalItem: Identifiable, Hashable {
        case asked(String)
        case answer(SupportFAQ)
        case topicQuestions(String)
        case handedOff
        var id: String {
            switch self {
            case .asked(let q): return "asked-\(q)"
            case .answer(let f): return "answer-\(f.id)"
            case .topicQuestions(let t): return "topic-\(t)"
            case .handedOff: return "handoff"
            }
        }
    }

    @State private var local: [LocalItem] = []
    @State private var draft = ""
    @State private var isSending = false
    @State private var sendError: String?
    @State private var helpfulIds: Set<String> = []

    private let bubbleMine = Color(red: 0x47 / 255, green: 0x8A / 255, blue: 0x6D / 255)

    private var firstName: String {
        let name = authViewModel.authService.currentUser?.name ?? ""
        return name.split(separator: " ").first.map(String.init) ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        Text("Today")
                            .font(.manrope(.caption))
                            .foregroundStyle(Theme.textMuted)
                            .frame(maxWidth: .infinity)

                        teamBubble(
                            firstName.isEmpty
                                ? "Hi 👋 How can we help? Pick a topic for quick answers, or message the team."
                                : "Hi \(firstName) 👋 How can we help? Pick a topic for quick answers, or message the team.",
                            name: "HelpDesk"
                        )
                        chipFlow(support.topics) { topic in
                            withAnimation { local.append(.topicQuestions(topic)) }
                        }
                        .padding(.leading, 36)

                        ForEach(support.messages) { message in
                            if message.sender == .user {
                                myBubble(message.text)
                            } else {
                                teamBubble(message.text, name: "\(message.adminName ?? "HelpDesk") · HelpDesk team")
                            }
                        }

                        ForEach(local) { item in
                            localView(item)
                        }

                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: local.count) { _, _ in scrollDown(proxy) }
                .onChange(of: support.messages.count) { _, _ in scrollDown(proxy) }
                .onAppear { scrollDown(proxy) }
            }
            suggestionsBar
            composer
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onAppear { hideMainTabBar.wrappedValue = true }
        .onDisappear {
            hideMainTabBar.wrappedValue = false
            support.closeChat()
        }
        .task { await support.openChat() }
        .alert("Couldn’t send", isPresented: Binding(get: { sendError != nil }, set: { if !$0 { sendError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(sendError ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Theme.surfaceRaised, in: Circle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Back")

            ZStack(alignment: .bottomTrailing) {
                markAvatar(40)
                Circle().fill(Theme.accent)
                    .frame(width: 11, height: 11)
                    .overlay(Circle().stroke(Theme.surface, lineWidth: 2.5))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("HelpDesk Support")
                    .font(.manrope(.headline, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("A support person will get back to you shortly")
                    .font(.manrope(.caption, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }

    // MARK: - Timeline pieces

    @ViewBuilder
    private func localView(_ item: LocalItem) -> some View {
        switch item {
        case .topicQuestions(let topic):
            VStack(alignment: .leading, spacing: 7) {
                Text(topic.uppercased())
                    .font(.manrope(.caption2, weight: .bold))
                    .foregroundStyle(Theme.textMuted)
                ForEach(support.questions(in: topic)) { faq in
                    questionRow(faq)
                }
            }
            .padding(.leading, 36)
        case .asked(let question):
            myBubble(question)
        case .answer(let faq):
            VStack(alignment: .leading, spacing: 8) {
                teamBubble(faq.answer, name: "HelpDesk")
                if helpfulIds.contains(faq.id) {
                    Text("Glad that helped!")
                        .font(.manrope(.caption, weight: .semibold))
                        .foregroundStyle(Theme.textMuted)
                        .padding(.leading, 36)
                } else {
                    HStack(spacing: 8) {
                        Text("Did this help?")
                            .font(.manrope(.caption))
                            .foregroundStyle(Theme.textMuted)
                        pill("Yes", filled: false) { helpfulIds.insert(faq.id) }
                        pill("Talk to a person", filled: true) {
                            Task { await talkToPerson(about: faq.question) }
                        }
                    }
                    .padding(.leading, 36)
                }
            }
        case .handedOff:
            Text("A support person will get back to you shortly, right here.")
                .font(.manrope(.caption, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
    }

    private func questionRow(_ faq: SupportFAQ) -> some View {
        Button {
            withAnimation {
                local.append(.asked(faq.question))
                local.append(.answer(faq))
            }
        } label: {
            HStack {
                Text(faq.question)
                    .font(.manrope(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline))
        }
        .buttonStyle(.plainTap)
    }

    private func myBubble(_ text: String) -> some View {
        HStack {
            Spacer(minLength: 60)
            Text(text)
                .font(.manrope(.body))
                .foregroundStyle(.white)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .background(bubbleMine, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20))
        }
    }

    private func teamBubble(_ text: String, name: String) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            markAvatar(28)
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.manrope(.caption2, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.leading, 2)
                Text(text)
                    .font(.manrope(.body))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(Theme.surfaceRaised, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 6, bottomTrailingRadius: 20, topTrailingRadius: 20))
            }
            Spacer(minLength: 40)
        }
    }

    private func markAvatar(_ size: CGFloat) -> some View {
        Image("HelpdeskMark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(.white)
            .frame(width: size * 0.6, height: size * 0.6)
            .frame(width: size, height: size)
            .background(Color(red: 34 / 255, green: 179 / 255, blue: 94 / 255), in: Circle())
    }

    private func pill(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.manrope(.caption, weight: .bold))
                .foregroundStyle(filled ? .black : Theme.textPrimary)
                .padding(.horizontal, 13)
                .frame(height: 30)
                .background(filled ? Color.white : Theme.surfaceRaised, in: Capsule())
        }
        .buttonStyle(.plainTap)
    }

    private func chipFlow(_ items: [String], onTap: @escaping (String) -> Void) -> some View {
        FlowLayout(spacing: 7) {
            ForEach(items, id: \.self) { item in
                Button { onTap(item) } label: {
                    Text(item)
                        .font(.manrope(.footnote, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(Theme.surface, in: Capsule())
                        .overlay(Capsule().stroke(Theme.hairline))
                }
                .buttonStyle(.plainTap)
            }
        }
    }

    // MARK: - Composer

    @ViewBuilder
    private var suggestionsBar: some View {
        let matches = support.suggestions(for: draft)
        if !matches.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(matches) { faq in
                        Button {
                            withAnimation {
                                local.append(.asked(faq.question))
                                local.append(.answer(faq))
                            }
                            draft = ""
                        } label: {
                            Text(faq.question)
                                .font(.manrope(.caption, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .background(Theme.surfaceRaised, in: Capsule())
                        }
                        .buttonStyle(.plainTap)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.vertical, 6)
            .background(Theme.surface)
        }
    }

    private var composer: some View {
        HStack(spacing: 6) {
            TextField("Ask a question…", text: $draft, axis: .vertical)
                .font(.manrope(.body))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1...5)
                .focused($composerFocused)
                .padding(.leading, 18)
                .padding(.vertical, 10)
            Button {
                Task { await sendDraft() }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(draft.isBlank ? Theme.textMuted : .black)
                    .frame(width: 40, height: 40)
                    .background(draft.isBlank ? Theme.surfaceRaised : .white, in: Circle())
            }
            .buttonStyle(.plainTap)
            .disabled(draft.isBlank || isSending)
            .padding(.trailing, 6)
        }
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Theme.hairline))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.surface)
    }

    // MARK: - Actions

    private func sendDraft() async {
        let text = draft
        guard !text.isBlank else { return }
        draft = ""
        isSending = true
        defer { isSending = false }
        do {
            try await support.send(text)
        } catch {
            draft = text
            sendError = error.localizedDescription
        }
    }

    private func talkToPerson(about question: String) async {
        do {
            try await support.send("I'd like to talk to a person about: \(question)")
            withAnimation { local.append(.handedOff) }
            composerFocused = true
        } catch {
            sendError = error.localizedDescription
        }
    }

    private func scrollDown(_ proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// Wraps chips onto new lines.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
