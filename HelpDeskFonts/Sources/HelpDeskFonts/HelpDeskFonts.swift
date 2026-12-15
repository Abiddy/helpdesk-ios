//
//  HelpDeskFonts.swift
//  HelpDeskFonts
//

import CoreText
import SwiftUI
import UIKit

public enum HelpDeskFonts {
    /// Variable Manrope (weights 200–800) — SIL Open Font License.
    public static let manrope = "Manrope"

    /// Call at app launch (e.g. AppDelegate). Registers bundled fonts from the package.
    public static func registerFonts() {
        let items: [(String, String)] = [
            ("Manrope[wght]", "ttf"),
        ]

        for (name, ext) in items {
            guard let url = Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fonts")
                ?? Bundle.module.url(forResource: name, withExtension: ext) else {
                #if DEBUG
                print("[HelpDeskFonts] Font not found: \(name).\(ext)")
                #endif
                continue
            }

            var error: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                #if DEBUG
                print("[HelpDeskFonts] Registered: \(name).\(ext)")
                #endif
            } else if let err = error?.takeRetainedValue() {
                #if DEBUG
                print("[HelpDeskFonts] Failed to register \(name): \(err)")
                #endif
            }
        }
    }

    /// Editorial serif for UIKit chrome (navigation bar). Uses iOS **New York**, not a bundled demo font.
    public static func uiSerif(size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title2)
        guard var descriptor = base.withDesign(.serif) else {
            return .systemFont(ofSize: size, weight: weight)
        }
        descriptor = descriptor.addingAttributes([
            UIFontDescriptor.AttributeName.traits: [
                UIFontDescriptor.TraitKey.weight: weight,
            ],
        ])
        return UIFont(descriptor: descriptor, size: size)
    }
}

// MARK: - SwiftUI: New York serif (headers / marketing)

public extension Font {
    /// Serif display style — maps to iOS New York. Replaces Recoleta DEMO (which watermarked ligatures like “fi”).
    static func recoleta(size: CGFloat = 38) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }

    static func recoletaHeader(size: CGFloat = 24) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }

    // MARK: Manrope (UI body)

    static func manrope(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        manropeScaled(baseSize: style.defaultPointSize, relativeTo: style, weight: weight)
    }

    static func manropeScaled(baseSize: CGFloat, relativeTo textStyle: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        let metrics = UIFontMetrics(forTextStyle: textStyle.uiFontTextStyle)
        let scaled = metrics.scaledValue(for: baseSize)
        return Font.custom(HelpDeskFonts.manrope, size: scaled, relativeTo: textStyle).weight(weight)
    }

    // MARK: Gilroy names → Manrope (backward compatibility)

    static func gilroy(size: CGFloat = 15) -> Font {
        manropeScaled(baseSize: size, relativeTo: .body, weight: .regular)
    }

    static func gilroySmall(size: CGFloat = 13) -> Font {
        manropeScaled(baseSize: size, relativeTo: .subheadline, weight: .regular)
    }

    static func gilroyCaption(size: CGFloat = 12) -> Font {
        manropeScaled(baseSize: size, relativeTo: .caption, weight: .regular)
    }

    static func gilroySubheadline(size: CGFloat = 14) -> Font {
        manropeScaled(baseSize: size, relativeTo: .subheadline, weight: .medium)
    }

    static func gilroyBody(size: CGFloat = 16) -> Font {
        manropeScaled(baseSize: size, relativeTo: .body, weight: .regular)
    }
}

// MARK: - Font.TextStyle → metrics

private extension Font.TextStyle {
    var uiFontTextStyle: UIFont.TextStyle {
        switch self {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .body: return .body
        case .callout: return .callout
        case .subheadline: return .subheadline
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        @unknown default: return .body
        }
    }

    var defaultPointSize: CGFloat {
        switch self {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline: return 17
        case .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        @unknown default: return 17
        }
    }
}
