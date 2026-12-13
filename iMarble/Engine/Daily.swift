import Foundation

/// The schoolyard of the day: one match per calendar date, the same on every device.
struct DailyChallenge: Equatable, Sendable {
    let date: String
    let mode: Mode
    let decade: Decade
    let level: Level = .rival

    init(date: String, dayOfYear: Int) {
        self.date = date
        let modes: [Mode] = [.ring, .hole, .line, .triangle, .covas]
        let decades: [Decade] = [.sixties, .seventies, .eighties, .nineties]
        mode = modes[dayOfYear % modes.count]
        decade = decades[dayOfYear % 4]
    }

    init(day: Date, calendar: Calendar = .current) {
        let key = DayKey.string(from: day, calendar: calendar)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: day) ?? 1
        self.init(date: key, dayOfYear: dayOfYear)
    }
}

enum DayKey {
    static func string(from date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Whole calendar days from `a` to `b`, by date only.
    static func daysBetween(_ a: String, _ b: String, calendar: Calendar = .current) -> Int? {
        guard let da = date(from: a, calendar: calendar), let db = date(from: b, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: da, to: db).day
    }
}
