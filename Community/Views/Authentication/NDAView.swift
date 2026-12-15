//
//  NDAView.swift
//  HelpDeskCommunity
//
//  First-launch Terms & Privacy acceptance (App Store–friendly).
//

import SwiftUI
import HelpDeskFonts

struct TermsAcceptanceView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var agreed = false

    private let cream = Constants.UI.feedNavBackground
    private let forestGreen = Constants.UI.feedNavTitleGreen
    private let terracotta = Color(red: 0.72, green: 0.42, blue: 0.28)

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                headerBlock
                guidelinesCard
                legalDocumentsBlock
                agreementRow
                continueButton
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(cream.ignoresSafeArea().allowsHitTesting(false))
    }

    private var headerBlock: some View {
        VStack(spacing: 16) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 52, weight: .medium))
                .foregroundStyle(forestGreen.opacity(0.85))

            Text("Terms of Use")
                .font(AppFonts.manrope(.title2, weight: .bold))
                .foregroundStyle(forestGreen)
                .multilineTextAlignment(.center)

            Text("Before you sign up or log in, please read and accept our Terms of Use (EULA).")
                .font(.manrope(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 8)
        }
        .padding(.top, 32)
    }

    private var guidelinesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            guidelineRow("HelpDesk has zero tolerance for objectionable content or abusive users. This includes harassment, hate speech, threats, sexual content, and scams.")
            guidelineRow("You can report any post, comment, help card, message, or profile, and block any user. Blocked users disappear from your feed immediately.")
            guidelineRow("We review every report within 24 hours. We remove offending content and permanently remove the users who posted it.")
            guidelineRow("Do not share private information without consent.")
            guidelineRow("HelpDesk does not provide professional medical, legal, or financial advice.")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
    }

    private var legalDocumentsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Legal documents")
                .font(.manrope(.caption, weight: .bold))
                .foregroundStyle(.secondary)
                .tracking(0.6)

            legalLinkRow(title: "Privacy Policy", url: Constants.Legal.privacyPolicy)
            legalLinkRow(title: "Terms of Service (EULA)", url: Constants.Legal.termsOfService)
            legalLinkRow(title: "Community Guidelines", url: Constants.Legal.communityGuidelines)
        }
        .padding(.horizontal, 4)
    }

    private var agreementRow: some View {
        Button {
            agreed.toggle()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: agreed ? "checkmark.square.fill" : "square")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(agreed ? forestGreen : Color(.systemGray3))
                    .frame(width: 44, height: 44)

                Text("I agree to the Terms of Service (EULA) and Privacy Policy. I understand there is zero tolerance for objectionable content or abusive behavior, and that violating it will get my content removed and my account banned.")
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plainTap)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Agree to terms")
        .accessibilityValue(agreed ? "Checked" : "Unchecked")
    }

    private var continueButton: some View {
        Button {
            authViewModel.acceptTermsAndPrivacy()
        } label: {
            Text("Continue")
                .font(.manrope(.headline, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 52)
                .background(agreed ? forestGreen : forestGreen.opacity(0.4))
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plainTap)
        .disabled(!agreed)
        .padding(.bottom, 8)
    }

    private func guidelineRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(forestGreen.opacity(0.75))
                .padding(.top, 2)
            Text(text)
                .font(.manrope(.subheadline))
                .foregroundStyle(.primary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func legalLinkRow(title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(title)
                    .font(.manrope(.subheadline, weight: .semibold))
                    .foregroundStyle(terracotta)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color(.systemGray4).opacity(0.7), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plainTap)
    }
}

// Legacy name kept so existing references compile during transition.
typealias NDAView = TermsAcceptanceView
