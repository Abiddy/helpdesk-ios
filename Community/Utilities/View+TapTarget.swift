//
//  View+TapTarget.swift
//  Helpdecks
//
//  iPad pointer / mouse clicks miss SwiftUI `.buttonStyle(.plain)` controls
//  unless the laid-out frame is explicitly a hit target. `scaledToFill`
//  images also overflow their frame and steal taps from nearby buttons.
//

import SwiftUI

/// Same look as `.plain`, but the full label frame receives taps.
struct PlainTapButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.78 : 1)
    }
}

extension ButtonStyle where Self == PlainTapButtonStyle {
    static var plainTap: PlainTapButtonStyle { PlainTapButtonStyle() }
}

extension View {
    /// Clip drawing *and* hit-testing to the view's frame.
    /// `.clipped()` alone does not stop overflowing `scaledToFill` images
    /// from eating taps on iPad.
    func clippedToTapBounds() -> some View {
        clipped()
            .contentShape(Rectangle())
    }
}
