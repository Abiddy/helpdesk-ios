//
//  ContentFilter.swift
//  Helpdecks
//
//  Blocks objectionable language on submit and masks it on display (App Review Guideline 1.2).
//

import Foundation

enum ContentFilter {
    /// Matched as whole words after normalization. Extend as reports come in.
    private static let blockedTerms: Set<String> = [
        "fuck", "fucker", "fucking", "fucked", "motherfucker", "fck", "fuk",
        "shit", "shitty", "bullshit",
        "bitch", "bitches", "bastard", "asshole", "dickhead", "cunt", "twat", "wanker",
        "whore", "slut", "hoe",
        "porn", "porno", "nudes", "blowjob", "handjob",
        "nigger", "nigga", "faggot", "fag", "retard", "retarded", "tranny", "chink", "spic", "kike", "paki",
        "kys", "killyourself",
        "rape", "rapist", "pedo", "pedophile",
    ]

    private static let blockedPhrases: [String] = [
        "kill yourself",
        "go die",
        "i will kill you",
        "send nudes",
    ]

    private static let leetMap: [Character: Character] = [
        "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i",
    ]

    static func containsObjectionableContent(_ text: String) -> Bool {
        let normalized = normalize(text)
        if blockedPhrases.contains(where: { normalized.contains($0) }) { return true }
        return words(in: normalized).contains { blockedTerms.contains($0) }
    }

    /// Throws `ContentFilterError.objectionable` if any of the texts contain blocked language.
    static func validate(_ texts: String...) throws {
        if texts.contains(where: containsObjectionableContent) {
            throw ContentFilterError.objectionable
        }
    }

    /// Replaces blocked words with asterisks, preserving everything else.
    static func masked(_ text: String) -> String {
        guard containsObjectionableContent(text) else { return text }
        var result = ""
        var token = ""

        func flush() {
            guard !token.isEmpty else { return }
            let key = String(token.lowercased().map { leetMap[$0] ?? $0 }.filter(\.isLetter))
            result += blockedTerms.contains(key) ? String(repeating: "*", count: token.count) : token
            token = ""
        }

        for ch in text {
            if ch.isLetter || ch.isNumber || leetMap[ch] != nil {
                token.append(ch)
            } else {
                flush()
                result.append(ch)
            }
        }
        flush()
        return result
    }

    private static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return String(folded.map { leetMap[$0] ?? $0 })
    }

    private static func words(in text: String) -> [String] {
        text.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }
}

enum ContentFilterError: LocalizedError {
    case objectionable

    var errorDescription: String? {
        "This contains language that isn't allowed on HelpDesk. Please edit it and try again."
    }
}
