//
//  UsernameGenerator.swift
//  Helpdecks
//

import Foundation

/// Builds default handles from the user’s display name (e.g. "Fatima Khan" → `fatimakhan`).
enum UsernameGenerator {
    /// Letters + digits only, lowercased, no dashes/spaces. Empty if nothing usable.
    static func fromDisplayName(_ name: String) -> String? {
        let collapsed = name
            .folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
        guard collapsed.count >= 3 else { return nil }
        if collapsed.count <= 24 { return collapsed }
        return String(collapsed.prefix(24))
    }

    /// Fallback when the display name can’t produce a valid handle.
    static func generate() -> String {
        let suffix = Int.random(in: 1000...9999)
        return "user\(suffix)"
    }

    /// Preferred base for a new account: name-derived, else `user####`.
    static func preferredBase(fromDisplayName name: String) -> String {
        fromDisplayName(name) ?? generate()
    }

    /// Unique candidates: base, base2, base3… then base + random digits.
    static func uniqueCandidates(base: String, limit: Int = 40) -> [String] {
        let root = String(base.prefix(24))
        var list: [String] = [root]
        for n in 2...limit {
            let suffix = "\(n)"
            let trimmed = String(root.prefix(max(1, 24 - suffix.count))) + suffix
            list.append(trimmed)
        }
        for _ in 0..<10 {
            let suffix = "\(Int.random(in: 10...99))"
            list.append(String(root.prefix(max(1, 24 - suffix.count))) + suffix)
        }
        return list
    }
}

enum AuthorHandle {
    static func format(_ username: String?) -> String {
        let trimmed = username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { return "@member" }
        if trimmed.hasPrefix("@") { return trimmed.lowercased() }
        return "@\(trimmed.lowercased())"
    }
}
