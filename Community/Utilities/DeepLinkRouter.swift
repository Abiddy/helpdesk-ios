//
//  DeepLinkRouter.swift
//  Helpdecks
//
//  Opens shared post links: https://<share site>/p/<id> (Universal Link) or helpdesk://post/<id>.
//

import SwiftUI

@MainActor
final class DeepLinkRouter: ObservableObject {
    struct PostLink: Identifiable, Equatable {
        let id: String
    }

    /// Set when a post link is opened; MainTabView shows that post's Help card.
    @Published var pendingPost: PostLink?

    func handle(_ url: URL) {
        guard let postId = Self.postId(from: url) else { return }
        pendingPost = PostLink(id: postId)
    }

    static func postId(from url: URL) -> String? {
        let parts = url.pathComponents.filter { $0 != "/" }
        // helpdesk://post/<id>  → host "post", path "/<id>"
        if url.scheme == "helpdesk", url.host == "post", let id = parts.first { return clean(id) }
        // https://<share site>/p/<id>
        if let i = parts.firstIndex(of: "p"), i + 1 < parts.count { return clean(parts[i + 1]) }
        return nil
    }

    private static func clean(_ id: String) -> String? {
        let ok = id.range(of: "^[A-Za-z0-9_-]{6,64}$", options: .regularExpression) != nil
        return ok ? id : nil
    }
}
