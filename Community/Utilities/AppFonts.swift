//
//  AppFonts.swift
//  Helpdecks
//

import SwiftUI
import HelpDeskFonts

/// Typography: **New York serif** for navigation titles and key headings; **Manrope** for body.
enum AppFonts {
    static func recoleta(size: CGFloat = 38) -> Font { Font.recoleta(size: size) }
    static func recoletaLarge(size: CGFloat = 48) -> Font { Font.recoleta(size: size) }
    static func recoletaHeader(size: CGFloat = 24) -> Font { Font.recoletaHeader(size: size) }

    // Manrope — prefer these over `.body` / `.subheadline` for in-screen copy.
    static func manrope(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        Font.manrope(style, weight: weight)
    }

    static func manropeFixed(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        Font.manropeScaled(baseSize: size, relativeTo: style, weight: weight)
    }

    /// Legacy name; maps to Manrope for existing call sites (e.g. HelpDeck body copy).
    static func gilroy(size: CGFloat = 15) -> Font { Font.gilroy(size: size) }
    static func gilroySmall(size: CGFloat = 13) -> Font { Font.gilroySmall(size: size) }
    static func gilroyCaption(size: CGFloat = 12) -> Font { Font.gilroyCaption(size: size) }
    static func gilroySubheadline(size: CGFloat = 14) -> Font { Font.gilroySubheadline(size: size) }
    static func gilroyBody(size: CGFloat = 16) -> Font { Font.gilroyBody(size: size) }
}
