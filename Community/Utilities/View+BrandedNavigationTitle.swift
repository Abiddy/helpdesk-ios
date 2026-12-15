//
//  View+BrandedNavigationTitle.swift
//  Helpdecks
//
//  SwiftUI’s default navigation titles use SF; this uses **New York serif** for app bar titles.
//

import SwiftUI
import HelpDeskFonts

extension View {
    /// Inline navigation title using **New York serif** (matches marketing / deck typography).
    func brandedNavigationTitle(_ title: String) -> some View {
        self
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(AppFonts.manrope(.headline, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
    }

    /// Inline navigation title using **Manrope** (body UI font) instead of Recoleta.
    func manropeNavigationTitle(_ title: String) -> some View {
        self
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(AppFonts.manrope(.headline, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
    }

    /// Home feed title — logo mark + New York serif in forest green (`HelpDesk`).
    func feedBrandedNavigationTitle(_ title: String = "HelpDesk") -> some View {
        self
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 7) {
                        Image("LandingLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                            .accessibilityHidden(true)
                        Text(title)
                            .font(AppFonts.manrope(.title3, weight: .bold))
                            .foregroundStyle(Constants.UI.feedNavTitleGreen)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
            }
    }
}
