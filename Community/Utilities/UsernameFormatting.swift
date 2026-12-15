//
//  UsernameFormatting.swift
//  Helpdecks
//

import Foundation

extension Post {
    var authorHandle: String {
        AuthorHandle.format(authorUsername)
    }
}

extension HelpCard {
    var authorHandle: String {
        AuthorHandle.format(authorUsername)
    }
}
