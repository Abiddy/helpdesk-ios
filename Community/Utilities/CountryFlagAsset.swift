//
//  CountryFlagAsset.swift
//  Helpdecks
//
//  Flags are the SVGs from **flag-icons** (same project as https://flagicons.lipis.dev/ ).
//  Add each file from https://github.com/lipis/flag-icons/tree/main/flags/4x3 as an
//  imageset named `Flag` + ISO 3166-1 alpha-2 uppercase (e.g. `in.svg` → `FlagIN.imageset`).
//

import UIKit

enum CountryFlagAsset {
    /// Asset catalog image name (e.g. `FlagIN`), or nil if no matching imageset exists.
    static func catalogImageName(isoAlpha2: String) -> String? {
        let code = isoAlpha2.uppercased()
        guard code.count == 2, code.allSatisfy({ $0.isLetter && $0.isASCII }) else { return nil }
        let name = "Flag\(code)"
        guard UIImage(named: name) != nil else { return nil }
        return name
    }
}
