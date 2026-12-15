//
//  LegalLink.swift
//  Helpdecks
//

import SwiftUI

enum LegalLink {
    static func open(_ url: URL) {
        UIApplication.shared.open(url)
    }
}

struct LegalInlineLink: View {
    let title: String
    let url: URL
    var font: Font = .manrope(.caption, weight: .bold)
    var color: Color = Color.primary.opacity(0.75)

    var body: some View {
        Button(title) {
            LegalLink.open(url)
        }
        .font(font)
        .foregroundStyle(color)
        .padding(.vertical, 6)
        .buttonStyle(.plainTap)
    }
}

struct LegalDocumentScreen: View {
    let title: String
    let url: URL
    let summary: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(summary)
                    .font(.manrope(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    LegalLink.open(url)
                } label: {
                    Text("View full \(title.lowercased())")
                        .font(.manrope(.subheadline, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Constants.UI.feedNavTitleGreen)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plainTap)
            }
            .padding(20)
        }
        .background(Constants.UI.feedNavBackground)
        .brandedNavigationTitle(title)
        .transparentNavigationBar()
    }
}
