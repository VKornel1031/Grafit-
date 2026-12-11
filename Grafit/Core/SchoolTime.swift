import Foundation

/// All school times are shown in Budapest time, wherever the phone is.
enum SchoolTime {
    static let zone = TimeZone(identifier: "Europe/Budapest")!
    static let locale = Locale(identifier: "hu_HU")
    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        c.locale = locale
        c.firstWeekday = 2
        return c
    }()

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f
    }()
    private static let isoFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()
    private static let local: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = zone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f
    }()
    private static let localMinutes: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = zone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f
    }()

    /// Offset timestamps are converted to Budapest; bare local times are read as Budapest time.
    static func parse(_ value: String) -> Date? {
        if let d = iso.date(from: value) ?? isoFraction.date(from: value) { return d }
        let trimmed = value.count > 19 ? String(value.prefix(19)) : value
        return local.date(from: trimmed) ?? localMinutes.date(from: trimmed)
    }

    static func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = locale; f.timeZone = zone; f.dateFormat = pattern
        return f.string(from: date)
    }
    static func time(_ date: Date) -> String { format(date, "HH:mm") }
}

/// A calendar day in Budapest, the equivalent of `java.time.LocalDate`.
struct Day: Hashable, Comparable, CustomStringConvertible, Codable {
    let year: Int, month: Int, day: Int

    init(year: Int, month: Int, day: Int) { self.year = year; self.month = month; self.day = day }
    init(_ date: Date) {
        let c = SchoolTime.calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }
    /// Parses the first ten characters, `yyyy-MM-dd`.
    init?(string: String) {
        let parts = string.prefix(10).split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        self.init(year: y, month: m, day: d)
    }
    static var today: Day { Day(Date()) }

    var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
    static func < (a: Day, b: Day) -> Bool { (a.year, a.month, a.day) < (b.year, b.month, b.day) }

    func at(hour: Int, minute: Int = 0) -> Date {
        SchoolTime.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
    var start: Date { at(hour: 0) }
    func adding(days: Int) -> Day { Day(SchoolTime.calendar.date(byAdding: .day, value: days, to: at(hour: 12))!) }
    func adding(years: Int) -> Day { Day(SchoolTime.calendar.date(byAdding: .year, value: years, to: at(hour: 12))!) }
    /// ISO day of week: Monday 1 … Sunday 7.
    var weekday: Int { (SchoolTime.calendar.component(.weekday, from: at(hour: 12)) + 5) % 7 + 1 }
    var monday: Day { adding(days: -(weekday - 1)) }
    func days(until other: Day) -> Int {
        SchoolTime.calendar.dateComponents([.day], from: at(hour: 12), to: other.at(hour: 12)).day ?? 0
    }
    func format(_ pattern: String) -> String { SchoolTime.format(at(hour: 12), pattern) }
}

enum Clock {
    static func millis() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
}
