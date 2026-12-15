//
//  LaunchLoadingView.swift
//  Helpdecks
//
//  White pulsing-logo screen while the session / profile is restoring.
//

import SwiftUI

struct LaunchLoadingView: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            Image("LandingLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 112, height: 112)
                .scaleEffect(pulse ? 1.08 : 0.92)
                .opacity(pulse ? 1 : 0.82)
                .animation(
                    .easeInOut(duration: 0.95).repeatForever(autoreverses: true),
                    value: pulse
                )
                .accessibilityLabel("HelpDesk")
        }
        .preferredColorScheme(.dark)
        .onAppear { pulse = true }
    }
}
