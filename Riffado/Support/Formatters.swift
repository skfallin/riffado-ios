import Foundation

enum Formatters {
    /// "45 s", "12 min", "1 h 12 min".
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total < 60 { return "\(total) s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }

    /// Read aloud by VoiceOver.
    static func spokenDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let allowed: Set<Duration.UnitsFormatStyle.Unit> = total < 60 ? [.seconds] : total < 3600 ? [.minutes] : [.hours, .minutes]
        return Duration.seconds(total).formatted(.units(allowed: allowed, width: .wide))
    }

    /// Player clock: "3:07" or "1:02:09".
    static func clock(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "0:00" }
        let total = max(0, Int(seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, secs)
            : String(format: "%d:%02d", minutes, secs)
    }

    static func dayTitle(_ day: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) { return "Yesterday" }
        let sameYear = calendar.isDate(day, equalTo: now, toGranularity: .year)
        return sameYear
            ? day.formatted(.dateTime.weekday(.wide).day().month(.wide))
            : day.formatted(.dateTime.day().month(.wide).year())
    }
}

struct DaySection: Identifiable, Hashable {
    let day: Date
    let items: [Recording]
    var id: Date { day }
}

enum Grouping {
    /// Newest day first, newest recording first inside a day.
    static func sections(_ items: [Recording], calendar: Calendar = .current) -> [DaySection] {
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.recordedAt) }
        return grouped
            .map { DaySection(day: $0.key, items: $0.value.sorted { $0.recordedAt > $1.recordedAt }) }
            .sorted { $0.day > $1.day }
    }
}
