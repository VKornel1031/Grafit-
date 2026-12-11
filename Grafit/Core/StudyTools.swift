import Foundation

struct StudyEntry: Hashable, Identifiable {
    var id: String
    var title: String
    var subject: String = ""
    var date: String
    var time: String = ""
    var minutes: Int = 30
    var kind: String = "task"          // task | study | event | checklist
    var done: Bool = false
    var notes: String = ""
    var examKey: String = ""
    var reminder: Int = -1             // minutes before; -1 = none

    func json() -> JSON {
        ["id": id, "title": title, "subject": subject, "date": date, "time": time, "minutes": minutes, "kind": kind,
         "done": done, "notes": notes, "examKey": examKey, "reminder": reminder]
    }
    static func parse(_ j: JSON) -> StudyEntry? {
        guard let id = j["id"] as? String, let title = j["title"] as? String, let date = j["date"] as? String else { return nil }
        return StudyEntry(id: id, title: title, subject: j.text("subject"), date: date, time: j.text("time"),
                          minutes: min(max(j.int("minutes", 30), 5), 720), kind: j.text("kind", "task"), done: j.bool("done"),
                          notes: j.text("notes"), examKey: j.text("examKey"), reminder: j.int("reminder", -1))
    }
}

extension SimulatedGrade {
    func json() -> JSON { ["subject": subject, "value": value, "weight": weight] }
}

let defaultCalendarKinds: Set<String> = ["Órarend", "Házi feladat", "Dolgozat", "Tanulás", "Saját feladat", "Saját esemény"]

struct StudyState: Equatable {
    var entries: [StudyEntry] = []
    var simulations: [SimulatedGrade] = []
    var examNotes: [String: String] = [:]
    var calendarId: String = ""          // EventKit calendar identifier (Android: calendar row id)
    var calendarSync: Bool = false
    var widgetGrades: Bool = false
    var calendarKinds: Set<String> = defaultCalendarKinds
    var goals: [String: Double] = [:]

    func json() -> String {
        JSONText.string(["goals": goals, "entries": entries.map { $0.json() }, "simulations": simulations.map { $0.json() },
                         "examNotes": examNotes, "calendarKinds": Array(calendarKinds).sorted(), "calendarId": calendarId,
                         "calendarSync": calendarSync, "widgetGrades": widgetGrades] as JSON)
    }
    static func parse(_ value: String?) -> StudyState {
        guard let value, let j = JSONText.parseObject(value) else { return StudyState() }
        var s = StudyState()
        s.entries = j.objects("entries").compactMap(StudyEntry.parse)
        s.simulations = j.objects("simulations").compactMap { o in
            guard let subject = o["subject"] as? String else { return nil }
            return SimulatedGrade(subject: subject, value: min(max(o.int("value", 5), 1), 5), weight: min(max(o.int("weight", 100), 1), 1000))
        }
        s.examNotes = (j["examNotes"] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]
        s.calendarId = j.text("calendarId")
        if s.calendarId == "-1" { s.calendarId = "" }
        s.calendarSync = j.bool("calendarSync")
        s.widgetGrades = j.bool("widgetGrades")
        if let kinds = j["calendarKinds"] as? [String] { s.calendarKinds = Set(kinds) }
        s.goals = ((j["goals"] as? JSON) ?? [:]).compactMapValues { v in
            guard let d = (v as? NSNumber)?.doubleValue, (1.0...5.0).contains(d) else { return nil }; return d
        }
        return s
    }
}

func taskKey(_ task: SchoolTask) -> String { task.taskId.ifBlank("\(task.kind)|\(task.subject)|\(task.date)|\(task.text)") }

struct MonthStatistic: Hashable { let month: String; let average: Double?; let count: Int }
func monthlyGradeStats(_ grades: [Grade]) -> [MonthStatistic] {
    let valid = grades.filter { $0.date.count >= 7 && $0.number != nil && $0.weight > 0 && $0.valueType == "Osztalyzat" }
    return Dictionary(grouping: valid) { String($0.date.prefix(7)) }.sorted { $0.key < $1.key }
        .map { MonthStatistic(month: $0.key, average: average($0.value), count: $0.value.count) }
}

struct CalendarItem: Hashable, Identifiable {
    let key: String, title: String, start: Date, end: Date, kind: String, notes: String
    var allDay: Bool = false
    var id: String { key }
}

func entryStart(_ entry: StudyEntry) -> Date? {
    guard let day = Day(string: entry.date) else { return nil }
    if entry.time.isBlank { return day.start }
    let parts = entry.time.split(separator: ":").compactMap { Int($0) }
    guard parts.count >= 2, (0...23).contains(parts[0]), (0...59).contains(parts[1]) else { return nil }
    return day.at(hour: parts[0], minute: parts[1])
}

func calendarItems(_ data: SchoolData, _ state: StudyState) -> [CalendarItem] {
    var items: [CalendarItem] = []
    for l in data.lessons where l.hasSubject && l.state != "Elmaradt" {
        items.append(CalendarItem(key: "lesson:\(l.id)", title: l.subject, start: l.start, end: l.end, kind: "Órarend",
                                  notes: [l.room, l.teacher, l.topic].filter { !$0.isBlank }.joined(separator: "\n")))
    }
    for task in data.tasks where ["Házi feladat", "Dolgozat"].contains(task.kind) {
        guard let day = Day(string: task.date), task.date.count == 10 else { continue }
        items.append(CalendarItem(key: "school:\(task.kind):\(taskKey(task))", title: "\(task.kind): \(task.subject)", start: day.start,
                                  end: day.adding(days: 1).start, kind: task.kind, notes: task.text, allDay: true))
    }
    for entry in state.entries where !entry.done && entry.kind != "checklist" {
        guard let start = entryStart(entry), let day = Day(string: entry.date) else { continue }
        let kind = entry.kind == "study" ? "Tanulás" : entry.kind == "event" ? "Saját esemény" : "Saját feladat"
        let end = entry.time.isBlank ? day.adding(days: 1).start : start.addingTimeInterval(Double(entry.minutes) * 60)
        items.append(CalendarItem(key: "personal:\(entry.id)", title: entry.title, start: start, end: end, kind: kind, notes: entry.notes, allDay: entry.time.isBlank))
    }
    return items.distinct(by: \.key).sorted { $0.start < $1.start }
}

/// Lower-case, accent-free, tag-free text for searching.
func searchKey(_ value: String) -> String {
    value.replacingOccurrences(of: "<[^>]*>", with: " ", options: .regularExpression)
        .folding(options: [.diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
}

struct SearchHit: Hashable, Identifiable {
    let kind: String, title: String, body: String, date: String
    var task: SchoolTask? = nil
    var lesson: Lesson? = nil
    var entry: StudyEntry? = nil
    var grade: Grade? = nil
    var id: String { "\(kind)|\(title)|\(date)|\(body.hashValue)|\(task?.id ?? lesson?.id ?? entry?.id ?? grade?.id ?? "")" }
}

func searchSchool(_ data: SchoolData, _ state: StudyState, _ query: String, hideGradeValues: Bool = false) -> [SearchHit] {
    let words = searchKey(query).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if words.isEmpty { return [] }
    var records: [SearchHit] = []
    records += data.tasks.map { SearchHit(kind: $0.kind, title: $0.subject, body: "\($0.teacher)\n\($0.text)", date: $0.date, task: $0) }
    records += data.lessons.map { SearchHit(kind: "Tanóra", title: $0.subject, body: "\($0.teacher)\n\($0.room)\n\($0.topic)", date: $0.day.description, lesson: $0) }
    records += data.grades.map { SearchHit(kind: "Jegy", title: hideGradeValues ? $0.subject : "\($0.subject): \($0.value)", body: "\($0.teacher)\n\($0.topic)", date: $0.date, grade: $0) }
    records += data.absences.map { SearchHit(kind: "Hiányzás", title: $0.subject, body: "\($0.state) · \($0.minutes) perc", date: $0.date) }
    records += state.entries.map { SearchHit(kind: "Saját terv", title: $0.title, body: "\($0.subject)\n\($0.notes)", date: $0.date, entry: $0) }
    records += state.examNotes.map { note in
        let exam = data.tasks.first { taskKey($0) == note.key }
        return SearchHit(kind: "Dolgozatjegyzet", title: exam?.subject ?? "Mentett dolgozatjegyzet", body: note.value, date: exam?.date ?? "")
    }
    return Array(records.filter { hit in
        let text = searchKey("\(hit.title) \(hit.body) \(hit.date) \(hit.kind)")
        return words.allSatisfy { text.contains($0) }
    }.sorted { $0.date > $1.date }.prefix(300))
}

/// Exported lessons are deleted only where the cache really covers that day.
func canRemoveExport(kind: String, day: Day, schoolCollectionsComplete: Bool, coverage: [(Day, Day)]) -> Bool {
    switch kind {
    case "personal": return true
    case "school": return schoolCollectionsComplete
    case "lesson": return coverage.contains { day >= $0.0 && day < $0.1 }
    default: return false
    }
}
