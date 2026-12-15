//
//  SkillsCatalog.swift
//  Helpdecks
//
//  Curated skills / professions for onboarding + profile.
//

import Foundation
import SwiftUI
import HelpDeskFonts

enum SkillsCatalog {
    /// Suggested skills users can pick (multi-select).
    static let suggested: [String] = [
        "Software Engineering",
        "Medicine",
        "Nursing",
        "Law",
        "Business",
        "Education",
        "Teaching",
        "Finance",
        "Accounting",
        "Design",
        "Marketing",
        "Real Estate",
        "Construction",
        "Healthcare",
        "Mental Health",
        "Writing",
        "Photography",
        "Customer Support",
        "Product Management",
        "Data Science",
        "HR",
        "Nonprofit",
        "Religion & Community",
        "Parenting",
        "Immigration",
        "Tech Support",
    ]

    static let maxSkills = 12
}

/// Horizontal wrapping skill badges (profile display).
struct SkillBadgesView: View {
    let skills: [String]
    var tint: Color = Constants.UI.helpCardTeal
    var compact: Bool = false

    var body: some View {
        if !skills.isEmpty {
            FlowSkillLayout(spacing: compact ? 6 : 8) {
                ForEach(skills, id: \.self) { skill in
                    Text(skill)
                        .font(.manrope(compact ? .caption2 : .caption, weight: .semibold))
                        .foregroundStyle(tint)
                        .padding(.horizontal, compact ? 8 : 10)
                        .padding(.vertical, compact ? 4 : 6)
                        .background(tint.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(tint.opacity(0.22), lineWidth: 1)
                        )
                }
            }
        }
    }
}

/// Simple wrapping layout for skill chips without external deps.
struct FlowSkillLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                y += rowHeight + spacing
                totalHeight = y
                x = 0
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            totalWidth = max(totalWidth, min(maxWidth, x - spacing))
        }
        totalHeight += rowHeight
        return CGSize(width: maxWidth.isFinite ? maxWidth : totalWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(size)
            )
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}

/// Multi-select skill chip grid for onboarding / edit profile.
struct SkillsPickerGrid: View {
    @Binding var selected: Set<String>
    var accent: Color = Constants.UI.helpCardTeal
    var onDark: Bool = false

    var body: some View {
        FlowSkillLayout(spacing: 10) {
            ForEach(SkillsCatalog.suggested, id: \.self) { skill in
                let isOn = selected.contains(skill)
                Button {
                    toggle(skill)
                } label: {
                    Text(skill)
                        .font(.manrope(.subheadline, weight: .semibold))
                        .foregroundStyle(chipForeground(isOn: isOn))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            Capsule(style: .continuous)
                                .fill(chipBackground(isOn: isOn))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(chipBorder(isOn: isOn), lineWidth: 1)
                        )
                }
                .buttonStyle(.plainTap)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private func chipForeground(isOn: Bool) -> Color {
        if isOn {
            return onDark ? Color.black.opacity(0.9) : .white
        }
        return onDark ? Color.white.opacity(0.85) : Color.primary.opacity(0.82)
    }

    private func chipBackground(isOn: Bool) -> Color {
        if isOn { return accent }
        return onDark ? Color.white.opacity(0.06) : Theme.surfaceRaised
    }

    private func chipBorder(isOn: Bool) -> Color {
        if isOn { return Color.clear }
        return onDark ? Color.white.opacity(0.2) : Theme.hairline
    }

    private func toggle(_ skill: String) {
        if selected.contains(skill) {
            selected.remove(skill)
        } else if selected.count < SkillsCatalog.maxSkills {
            selected.insert(skill)
        }
    }
}
