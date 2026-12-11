import Foundation

/// Firka's full-collection reconciliation and half-open timetable replacement.
final class SchoolCache: @unchecked Sendable {
    private let store: StringStore
    private let lock = NSRecursiveLock()
    init(_ store: StringStore) { self.store = store }

    private func raw() -> JSON { store.read("school").flatMap(JSONText.parseObject) ?? [:] }

    func read() -> SchoolData? { lock.lock(); defer { lock.unlock() }; return SchoolData.parse(raw()) }
    func snapshot() -> JSON { lock.lock(); defer { lock.unlock() }; return raw() }

    func update(_ edit: (inout JSON) throws -> Void) throws {
        lock.lock(); defer { lock.unlock() }
        var data = raw()
        try edit(&data)
        if ["homework", "tests", "notices", "notes"].contains(where: { data.has($0) }) {
            let tasks = data.objects("homework").map(SchoolTask.homework) + data.objects("tests").map(SchoolTask.exam) +
                data.objects("notices").map(SchoolTask.notice) + data.objects("notes").map(SchoolTask.note)
            data["tasks"] = tasks.distinct().map { $0.json() }
        }
        try store.write("school", JSONText.string(data))
    }

    func replace(_ key: String, _ rows: [JSON]) throws { try update { $0[key] = rows } }

    func mergeMessages(_ key: String, _ rows: [JSON]) throws {
        try update { data in
            var order: [String] = [], merged: [String: JSON] = [:]
            for row in data.objects(key) + rows {
                let uid = row.text("Uid")
                if merged[uid] == nil { order.append(uid) }
                merged[uid] = row
            }
            data[key] = order.map { merged[$0]! }
        }
    }

    static func ranges(_ data: JSON) -> [(Day, Day)] {
        data.objects("lessonRanges").compactMap { r in
            guard let f = Day(string: r.text("from")), let t = Day(string: r.text("to")) else { return nil }
            return (f, t)
        }
    }

    /// Validate the whole response before anything is removed from the cached range.
    func replaceLessons(from: Day, to: Day, rows: [JSON]) throws {
        let fresh = try rows.map { ($0, try Lesson.parse($0)) }.filter { $0.1.day >= from && $0.1.day < to }
        try update { data in
            let before = Self.ranges(data)
            let old = data.objects("lessons").compactMap { try? Lesson.parse($0) }.filter { $0.day >= from && $0.day < to }
            let changes = timetableChanges(old: old, fresh: fresh.map(\.1),
                                           covered: { day in before.contains { day >= $0.0 && day < $0.1 } }, at: Clock.millis())
            let history = (data.objects("lessonChanges").map(LessonChange.parse) + changes).distinct(by: \.id).suffix(100)
            data["lessonChanges"] = history.map { $0.json() }
            let retained = data.objects("lessons").filter { row in
                guard let start = SchoolTime.parse(row.text("KezdetIdopont")) else { return false }
                let d = Day(start); return d < from || d >= to
            }
            var order: [String] = [], combined: [String: JSON] = [:]
            for row in retained + fresh.map(\.0) {
                let uid = row.text("Uid")
                if combined[uid] == nil { order.append(uid) }
                combined[uid] = row
            }
            data["lessons"] = order.map { combined[$0]! }
            var merged: [(Day, Day)] = []
            for range in (before + [(from, to)]).sorted(by: { $0.0 < $1.0 }) {
                if let last = merged.last, range.0 <= last.1 { merged[merged.count - 1] = (last.0, max(last.1, range.1)) }
                else { merged.append(range) }
            }
            data["lessonRanges"] = merged.map { ["from": $0.0.description, "to": $0.1.description] }
        }
    }

    func coversLessons(from: Day, to: Day) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return Self.ranges(raw()).contains { $0.0 <= from && $0.1 >= to }
    }

    static func firstSchoolDay(_ date: Day) -> Day {
        let start = Day(year: date.year, month: 9, day: 1)
        return date < start ? Day(year: date.year - 1, month: 9, day: 1) : start
    }
    static func chunks(from: Day, to: Day) -> [(Day, Day)] {
        var result: [(Day, Day)] = [], cursor = from
        while cursor < to { let end = min(cursor.adding(days: 14), to); result.append((cursor, end)); cursor = end }
        return result
    }
}
