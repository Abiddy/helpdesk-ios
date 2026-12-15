//
//  Date+PostDisplay.swift
//  HelpDeskCommunity
//
//  Relative labels for posts without seconds or per-second UI updates.
//

import Foundation

extension Date {
    /// Minutes → hours → days (then a short date). No seconds; use with plain `Text` so it does not tick every second.
    func timeAgoForPost(from reference: Date = Date()) -> String {
        let interval = reference.timeIntervalSince(self)
        guard interval >= 0 else { return "now" }

        let minutes = Int(interval / 60)
        let hours = Int(interval / 3600)
        let days = Int(interval / 86_400)

        if minutes < 1 {
            return "just now"
        }
        if minutes < 60 {
            return "\(minutes) min"
        }
        if hours < 24 {
            return hours == 1 ? "1 hr" : "\(hours) hr"
        }
        if days < 7 {
            return days == 1 ? "1 day" : "\(days) days"
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        formatter.locale = Locale.autoupdatingCurrent
        return formatter.string(from: self)
    }

    /// Longer-form age for help cards, e.g. "1 mth, 8 days".
    func helpCardAgeDisplay(from reference: Date = Date()) -> String {
        guard self <= reference else { return "just now" }

        let calendar = Calendar.current
        let months = calendar.dateComponents([.month], from: self, to: reference).month ?? 0

        if months >= 1 {
            let afterMonths = calendar.date(byAdding: .month, value: months, to: self) ?? self
            let days = max(0, calendar.dateComponents([.day], from: afterMonths, to: reference).day ?? 0)
            if days > 0 {
                let monthLabel = months == 1 ? "1 mth" : "\(months) mth"
                let dayLabel = days == 1 ? "1 day" : "\(days) days"
                return "\(monthLabel), \(dayLabel)"
            }
            return months == 1 ? "1 mth" : "\(months) mth"
        }

        return timeAgoForPost(from: reference)
    }

    /// Compact labels for chat rows, e.g. `2m`, `1h`, `3d`.
    func compactChatTime(from reference: Date = Date()) -> String {
        let interval = reference.timeIntervalSince(self)
        guard interval >= 0 else { return "now" }

        let minutes = Int(interval / 60)
        let hours = Int(interval / 3600)
        let days = Int(interval / 86_400)

        if minutes < 1 { return "now" }
        if minutes < 60 { return "\(minutes)m" }
        if hours < 24 { return "\(hours)h" }
        if days < 7 { return "\(days)d" }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }
}
