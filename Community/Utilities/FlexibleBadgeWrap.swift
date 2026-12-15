//
//  FlexibleBadgeWrap.swift
//  Helpdecks
//
//  Left-aligned wrapping layout for group name capsules on post cards.
//

import SwiftUI
import HelpDeskFonts

struct FlexibleBadgeWrap: View {
    let names: [String]

    var body: some View {
        BadgeFlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(names, id: \.self) { name in
                Text(name)
                    .font(.manrope(.caption, weight: .medium))
                    .foregroundColor(.primary.opacity(0.75))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Constants.UI.helpCardCategoryBackground)
                    .clipShape(Capsule())
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Flows subviews left-to-right, wrapping to the next line at the container edge.
private struct BadgeFlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = arrange(subviews: subviews, maxWidth: maxWidth)
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, rows.count - 1))
        let width = maxWidth.isFinite ? maxWidth : (rows.map(\.width).max() ?? 0)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let rows = arrange(subviews: subviews, maxWidth: bounds.width)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            for item in row.items {
                subviews[item.index].place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct RowItem {
        let index: Int
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            let itemWidth = min(size.width, maxWidth.isFinite ? maxWidth : size.width)
            let item = RowItem(index: index, size: CGSize(width: itemWidth, height: size.height))
            if !current.items.isEmpty, current.width + spacing + itemWidth > maxWidth {
                rows.append(current)
                current = Row()
            }
            if !current.items.isEmpty {
                current.width += spacing
            }
            current.width += itemWidth
            current.height = max(current.height, size.height)
            current.items.append(item)
        }
        if !current.items.isEmpty {
            rows.append(current)
        }
        return rows
    }
}
