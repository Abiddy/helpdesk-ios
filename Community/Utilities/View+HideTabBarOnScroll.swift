//
//  View+HideTabBarOnScroll.swift
//  Helpdecks
//
//  Facebook-style: hide floating tab bar when scrolling down (finger up),
//  show again when scrolling up (finger down).
//

import SwiftUI

extension View {
    /// Collapses a floating tab bar while the user scrolls down through content.
    func hideTabBarOnScroll(_ isCollapsed: Binding<Bool>, threshold: CGFloat = 3.5) -> some View {
        self.onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y
        } action: { oldY, newY in
            let delta = newY - oldY
            guard abs(delta) >= threshold else { return }

            // Near/over the top — always show the bar.
            if newY <= 8 {
                if isCollapsed.wrappedValue {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                        isCollapsed.wrappedValue = false
                    }
                }
                return
            }

            if delta > 0 {
                // Content moving up (finger swipe up) → hide.
                if !isCollapsed.wrappedValue {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                        isCollapsed.wrappedValue = true
                    }
                }
            } else {
                // Content moving down (finger swipe down) → show.
                if isCollapsed.wrappedValue {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                        isCollapsed.wrappedValue = false
                    }
                }
            }
        }
    }
}
