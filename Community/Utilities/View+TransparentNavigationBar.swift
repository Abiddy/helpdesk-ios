//
//  View+TransparentNavigationBar.swift
//  Helpdecks
//
//  SwiftUI draws its own navigation bar material on top of UIKit appearance unless these run
//  in each navigation context. Pair with `AppDelegate.configureNavigationBarAppearance()`.
//

import SwiftUI

extension View {
    func transparentNavigationBar() -> some View {
        self
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
    }

    /// Opaque bar matching `Theme.background` — use on Home so content doesn’t show through the nav.
    func solidSystemNavigationBar() -> some View {
        self
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
    }

    /// Cream feed header with a subtle bottom divider.
    func feedNavigationBar() -> some View {
        self
            .toolbarBackground(Constants.UI.feedNavBackground, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
    }
}
