//
//  CountryFlagEmoji.swift
//  Helpdecks
//
//  Maps stored country names / ISO codes to regional-indicator flag emoji.
//

import Foundation

enum CountryFlagEmoji {
    /// ISO 3166-1 alpha-2, or empty if unknown.
    static func isoAlpha2(from stored: String?) -> String {
        guard let raw = stored?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return "" }
        let lower = raw.lowercased()
        switch lower {
        case "us", "usa", "united states", "united states of america": return "US"
        case "india": return "IN"
        case "pakistan": return "PK"
        case "saudi arabia", "saudi": return "SA"
        case "uae", "united arab emirates": return "AE"
        default:
            let upper = raw.uppercased()
            if upper.count == 2, upper.allSatisfy({ $0.isLetter }) {
                return upper
            }
            return ""
        }
    }

    /// Flag emoji, or globe fallback.
    static func emoji(from stored: String?) -> String {
        let code = isoAlpha2(from: stored)
        guard code.count == 2 else { return "🌍" }
        let base: UInt32 = 127397
        var scalars = String.UnicodeScalarView()
        for v in code.unicodeScalars {
            guard let scalar = UnicodeScalar(base + v.value) else { continue }
            scalars.append(scalar)
        }
        return String(scalars)
    }
}
