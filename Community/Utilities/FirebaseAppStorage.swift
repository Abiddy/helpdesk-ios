//
//  FirebaseAppStorage.swift
//  HelpDeskCommunity
//
//  Resolves the Storage bucket from GoogleService-Info so uploads use the same bucket as the Firebase console.
//

import Foundation
import FirebaseStorage

enum FirebaseAppStorage {
    /// `gs://…` URL built from `STORAGE_BUCKET` in GoogleService-Info.plist, or nil if missing.
    private static var gsRootURL: String? {
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let plist = NSDictionary(contentsOfFile: path),
              let bucket = plist["STORAGE_BUCKET"] as? String,
              !bucket.isEmpty else {
            return nil
        }
        return "gs://\(bucket)"
    }

    /// Default Firebase Storage for this app (explicit bucket when plist provides one).
    static var storage: Storage {
        if let gs = gsRootURL {
            return Storage.storage(url: gs)
        }
        return Storage.storage()
    }
}
