import Foundation

/// Extra tools are local to an account and never write to KRÉTA.
struct ExcuseRecord: Hashable, Identifiable {
    var date: String
    var deadline: String = ""
    var notes: String = ""
    var status: String = "pending"      // pending | submitted | accepted
    var attachment: String = ""
    var fileName: String = ""
    var mime: String = ""
    var remind: Bool = false
    var id: String { date }
    func json() -> JSON {
        ["date": date, "deadline": deadline, "notes": notes, "status": status, "attachment": attachment,
         "fileName": fileName, "mime": mime, "remind": remind]
    }
    static func parse(_ j: JSON) -> ExcuseRecord? {
        guard let date = j["date"] as? String else { return nil }
        return ExcuseRecord(date: date, deadline: j.text("deadline"), notes: j.text("notes"), status: j.text("status", "pending"),
                            attachment: j.text("attachment"), fileName: j.text("fileName"), mime: j.text("mime"), remind: j.bool("remind"))
    }
}

struct RoomPin: Hashable { var room: String; var x: Double; var y: Double
    func json() -> JSON { ["room": room, "x": x, "y": y] }
}

struct SchoolFloor: Hashable, Identifiable {
    var id: String
    var name: String
    var attachment: String
    var mime: String
    var pins: [RoomPin] = []
    func json() -> JSON { ["id": id, "name": name, "attachment": attachment, "mime": mime, "pins": pins.map { $0.json() }] }
    static func parse(_ j: JSON) -> SchoolFloor? {
        guard let id = j["id"] as? String, let name = j["name"] as? String, let attachment = j["attachment"] as? String else { return nil }
        return SchoolFloor(id: id, name: name, attachment: attachment, mime: j.text("mime"), pins: j.objects("pins").compactMap { p in
            guard let room = p["room"] as? String else { return nil }
            return RoomPin(room: room, x: min(max(p.double("x", 0), 0), 1), y: min(max(p.double("y", 0), 0), 1))
        })
    }
}

struct SchoolExtras: Equatable {
    var excuses: [ExcuseRecord] = []
    var floors: [SchoolFloor] = []
    var changesNotify: Bool = false
    var notifiedChanges: Set<String> = []
    var catchUpDone: Set<String> = []

    func json() -> String {
        JSONText.string(["excuses": excuses.map { $0.json() }, "floors": floors.map { $0.json() }, "changesNotify": changesNotify,
                         "notifiedChanges": Array(notifiedChanges), "catchUpDone": Array(catchUpDone)] as JSON)
    }
    static func parse(_ raw: String?) -> SchoolExtras {
        guard let raw, let j = JSONText.parseObject(raw) else { return SchoolExtras() }
        return SchoolExtras(excuses: j.objects("excuses").compactMap(ExcuseRecord.parse), floors: j.objects("floors").compactMap(SchoolFloor.parse),
                            changesNotify: j.bool("changesNotify"), notifiedChanges: Set(j["notifiedChanges"] as? [String] ?? []),
                            catchUpDone: Set(j["catchUpDone"] as? [String] ?? []))
    }
}

struct CatchUpItem: Hashable, Identifiable {
    let key: String, title: String, date: String, notes: String
    var task: SchoolTask? = nil
    var lesson: Lesson? = nil
    var id: String { key }
}

private func identity(_ id: String?) -> String? {
    guard let id else { return nil }
    let v = String(id.split(separator: ",", omittingEmptySubsequences: false).first ?? "").trimmingCharacters(in: .whitespaces).lowercased()
    return v.isEmpty || v == "0" ? nil : v
}

func catchUpItems(_ data: SchoolData, from: Day, to: Day, now: Day) -> [CatchUpItem] {
    guard from <= to else { return [] }
    let lessons = data.lessons.filter { $0.hasSubject && $0.state != "Elmaradt" && $0.day >= from && $0.day <= to }
    func related(_ task: SchoolTask) -> Bool {
        lessons.contains { lesson in
            if let a = identity(lesson.subjectId), let b = identity(task.subjectId) { return a == b }
            return searchKey(task.subject).trimmingCharacters(in: .whitespaces) == searchKey(lesson.subject).trimmingCharacters(in: .whitespaces)
        }
    }
    let lessonItems = lessons.map {
        CatchUpItem(key: "lesson:\($0.id)", title: $0.subject, date: $0.day.description,
                    notes: $0.topic.ifBlank("A letöltött órán nincs megadva tananyag."), lesson: $0)
    }
    let taskItems = data.tasks.filter { task in
        guard let date = Day(string: task.date), ["Házi feladat", "Dolgozat"].contains(task.kind) else { return false }
        return (date >= from && date <= to) || (task.kind == "Dolgozat" && date >= now && date <= now.adding(days: 14) && related(task))
    }.map { CatchUpItem(key: "task:\(taskKey($0))", title: "\($0.kind) · \($0.subject)", date: $0.date, notes: $0.text, task: $0) }
    return (lessonItems + taskItems).distinct(by: \.key).sorted { $0.date < $1.date }
}

struct WorkloadDay: Hashable, Identifiable {
    let date: Day, lessons: Int, homework: Int, tests: Int, personal: Int, items: [CalendarItem]
    var id: Day { date }
    var score: Int { lessons + homework * 2 + tests * 4 + personal * 2 }
    var level: String { score >= 16 ? "Sűrű nap" : score >= 8 ? "Közepes terhelés" : score > 0 ? "Könnyebb nap" : "Nincs mentett teendő" }
}

func workload(_ data: SchoolData, _ study: StudyState, from: Day, days: Int = 14) -> [WorkloadDay] {
    let events = Dictionary(grouping: calendarItems(data, study)) { Day($0.start) }
    return (0..<min(max(days, 1), 31)).map { offset in
        let date = from.adding(days: offset)
        let items = events[date] ?? []
        return WorkloadDay(date: date, lessons: items.filter { $0.kind == "Órarend" }.count,
                           homework: items.filter { $0.kind == "Házi feladat" }.count, tests: items.filter { $0.kind == "Dolgozat" }.count,
                           personal: items.filter { $0.key.hasPrefix("personal:") }.count, items: items)
    }
}

struct YearMonth: Hashable, Comparable {
    let year: Int, month: Int
    init(year: Int, month: Int) { self.year = year; self.month = month }
    init(_ day: Day) { year = day.year; month = day.month }
    static var current: YearMonth { YearMonth(Day.today) }
    func adding(months: Int) -> YearMonth {
        let total = year * 12 + (month - 1) + months
        return YearMonth(year: total / 12, month: total % 12 + 1)
    }
    func contains(_ date: String) -> Bool { Day(string: date).map { YearMonth($0) == self } ?? false }
    static func < (a: YearMonth, b: YearMonth) -> Bool { (a.year, a.month) < (b.year, b.month) }
    var firstDay: Day { Day(year: year, month: month, day: 1) }
}

struct MonthlyRecap {
    let month: YearMonth, numericCount: Int, average: Double?, previousAverage: Double?
    let distribution: [Int: Int], strongest: String?, improved: String?, improvement: Double?
    let absenceCount: Int, lateMinutes: Int, completed: Int, homework: Int, exams: Int, activeDays: Int
}

func monthlyRecap(_ data: SchoolData, _ study: StudyState, month: YearMonth) -> MonthlyRecap {
    let previousMonth = month.adding(months: -1)
    let grades = data.grades.filter { month.contains($0.date) && $0.number != nil && $0.weight > 0 && $0.valueType == "Osztalyzat" }
    let previous = data.grades.filter { previousMonth.contains($0.date) }
    let groups = data.gradeSummaries()
    let averages: [(String, Double)] = groups.compactMap { g in average(g.grades.filter { month.contains($0.date) }).map { (g.name, $0) } }
    let improvements: [(String, Double)] = groups.compactMap { g in
        guard let c = average(g.grades.filter { month.contains($0.date) }), let b = average(g.grades.filter { previousMonth.contains($0.date) }), c > b else { return nil }
        return (g.name, c - b)
    }
    let best = improvements.max { $0.1 < $1.1 }
    let strongest = averages.max { a, b in a.1 != b.1 ? a.1 < b.1 : a.0 > b.0 }?.0
    let absences = data.absences.filter { month.contains($0.date) }
    var distribution: [Int: Int] = [:]
    for n in 1...5 { distribution[n] = grades.filter { $0.number == n }.count }
    return MonthlyRecap(month: month, numericCount: grades.count, average: average(grades), previousAverage: average(previous),
                        distribution: distribution, strongest: strongest, improved: best?.0, improvement: best?.1,
                        absenceCount: absences.filter { $0.minutes == 0 }.count, lateMinutes: absences.reduce(0) { $0 + $1.minutes },
                        completed: study.entries.filter { $0.done && $0.kind != "checklist" && month.contains($0.date) }.count,
                        homework: data.tasks.filter { $0.kind == "Házi feladat" && month.contains($0.date) }.count,
                        exams: data.tasks.filter { $0.kind == "Dolgozat" && month.contains($0.date) }.count,
                        activeDays: Set(grades.map(\.date)).count)
}

func excuseStillNeeded(_ data: SchoolData?, _ date: String) -> Bool {
    let rows = (data?.absences ?? []).filter { $0.date == date }
    return rows.isEmpty || rows.contains { searchKey($0.state).trimmingCharacters(in: .whitespaces) != "igazolt" }
}

func excuseReminder(_ record: ExcuseRecord, _ data: SchoolData?) -> StudyEntry? {
    guard record.remind, record.status != "submitted", !record.deadline.isBlank, excuseStillNeeded(data, record.date),
          Day(string: record.deadline) != nil else { return nil }
    return StudyEntry(id: "excuse:\(record.date)", title: "Hiányzásigazolás határideje", date: record.deadline, time: "08:00",
                      notes: "Hiányzás: \(record.date)", reminder: 0)
}

/// A completed month is the usual recap; a first-install preview needs no waiting.
func preferredRecapMonth(_ data: SchoolData?, _ study: StudyState, current: YearMonth) -> YearMonth {
    let previous = current.adding(months: -1)
    let dates = (data?.grades.map(\.date) ?? []) + (data?.absences.map(\.date) ?? []) + (data?.tasks.map(\.date) ?? []) + study.entries.map(\.date)
    return dates.contains { previous.contains($0) } ? previous : current
}
