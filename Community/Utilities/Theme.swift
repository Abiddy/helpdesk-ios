//
//  Theme.swift
//  Community
//
//  Dark ivy palette. Every screen reads its surfaces and text colours from here,
//  so the whole app stays consistent and can be re-tuned in one place.
//

import SwiftUI

enum Theme {
    private static func hex(_ v: UInt32, _ a: Double = 1) -> Color {
        Color(
            red: Double((v >> 16) & 0xFF) / 255,
            green: Double((v >> 8) & 0xFF) / 255,
            blue: Double(v & 0xFF) / 255,
            opacity: a
        )
    }

    // Surfaces (darkest → lightest)
    static let background = hex(0x0B1410)      // app canvas — very dark ivy
    static let surface = hex(0x111D17)         // cards, rows, sheets
    static let surfaceRaised = hex(0x1A2922)   // fields, chips, unselected pills
    static let hairline = Color.white.opacity(0.08)

    // Text
    static let textPrimary = hex(0xE8EFEA)
    static let textSecondary = hex(0xB3C2B9)
    static let textMuted = hex(0x8A9C92)

    // Brand
    static let accent = hex(0x2FC46D)          // Leaf green, lifted for dark backgrounds
    static let accentDeep = hex(0x22B35E)

    // Tinted chips (dark versions of the light pastel tints)
    static let greenTint = hex(0x163322)
    static let greenInk = hex(0x7BE3A4)
    static let amberTint = hex(0x3A2A12)
    static let amberInk = hex(0xF5B860)
    static let blueTint = hex(0x152742)
    static let blueInk = hex(0x8AB4FF)
    static let pinkTint = hex(0x3A1830)
    static let pinkInk = hex(0xF29AC8)

    static let uiBackground = UIColor(red: 0x0B / 255, green: 0x14 / 255, blue: 0x10 / 255, alpha: 1)
}
