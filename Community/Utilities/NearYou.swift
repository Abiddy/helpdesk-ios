//
//  NearYou.swift
//  Helpdecks
//
//  Picks the "Near you" circle from the person's real location (no hard-coded city).
//

import Foundation

enum NearYou {
    struct Match {
        let circle: Circle
        /// What the card shows, e.g. "Austin, TX" or "Lahore, Pakistan".
        let title: String
    }

    /// The catalog's `country` value for each ISO country code we have circles for.
    private static let catalogCountryByISO: [String: [String]] = [
        "US": ["US", "United States"],
        "IN": ["India"],
        "PK": ["Pakistan"],
        "SA": ["Saudi Arabia"],
        "AE": ["UAE", "United Arab Emirates"],
        "CA": ["Canada"],
    ]

    static let usStateByCode: [String: String] = [
        "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas", "CA": "California",
        "CO": "Colorado", "CT": "Connecticut", "DE": "Delaware", "FL": "Florida", "GA": "Georgia",
        "HI": "Hawaii", "ID": "Idaho", "IL": "Illinois", "IN": "Indiana", "IA": "Iowa",
        "KS": "Kansas", "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine", "MD": "Maryland",
        "MA": "Massachusetts", "MI": "Michigan", "MN": "Minnesota", "MS": "Mississippi", "MO": "Missouri",
        "MT": "Montana", "NE": "Nebraska", "NV": "Nevada", "NH": "New Hampshire", "NJ": "New Jersey",
        "NM": "New Mexico", "NY": "New York", "NC": "North Carolina", "ND": "North Dakota", "OH": "Ohio",
        "OK": "Oklahoma", "OR": "Oregon", "PA": "Pennsylvania", "RI": "Rhode Island", "SC": "South Carolina",
        "SD": "South Dakota", "TN": "Tennessee", "TX": "Texas", "UT": "Utah", "VT": "Vermont",
        "VA": "Virginia", "WA": "Washington", "WV": "West Virginia", "WI": "Wisconsin", "WY": "Wyoming",
    ]

    /// US → the person's state circle; elsewhere → their city circle, else their country circle.
    static func match(in groups: [Circle], city: String?, region: String?, countryCode: String?) -> Match? {
        guard let iso = countryCode?.uppercased(), let countryNames = catalogCountryByISO[iso] else { return nil }
        let inCountry = groups.filter { countryNames.contains($0.country ?? "") }
        let countryCircle = inCountry.first { $0.isCountryLevelGroup }
        let cityName = city?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty

        if iso == "US" {
            let raw = region?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let stateName = usStateByCode[raw.uppercased()] ?? raw
            let stateCode = usStateByCode.first { $0.value.caseInsensitiveCompare(stateName) == .orderedSame }?.key
            if let state = inCountry.first(where: { !$0.isCountryLevelGroup && $0.name.caseInsensitiveCompare(stateName) == .orderedSame }) {
                let title = [cityName, stateCode ?? state.name].compactMap { $0 }.joined(separator: ", ")
                return Match(circle: state, title: title)
            }
            if let countryCircle { return Match(circle: countryCircle, title: cityName ?? countryCircle.name) }
            return nil
        }

        let countryLabel = countryNames.first ?? iso
        if let cityName,
           let cityCircle = inCountry.first(where: { !$0.isCountryLevelGroup && $0.name.caseInsensitiveCompare(cityName) == .orderedSame }) {
            return Match(circle: cityCircle, title: "\(cityCircle.name), \(countryLabel)")
        }
        if let countryCircle {
            return Match(circle: countryCircle, title: [cityName, countryCircle.name].compactMap { $0 }.joined(separator: ", "))
        }
        return nil
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
