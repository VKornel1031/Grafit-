import Foundation

struct SubjectGrades: Hashable { let name: String; var grades: [Grade] }

private func cleanSubjectName(_ name: String) -> String {
    var s = name.precomposedStringWithCanonicalMapping
    s = s.replacingOccurrences(of: "[\u{200B}\u{FEFF}\u{2060}\u{00AD}]", with: "", options: .regularExpression)
    s = s.replacingOccurrences(of: "[\\s\\p{Z}]+", with: " ", options: .regularExpression)
    return s.trimmingCharacters(in: .whitespaces)
}
private func normalisedSubjectId(_ id: String?) -> String? {
    guard let id else { return nil }
    let value = String(id.split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
        .trimmingCharacters(in: .whitespaces).lowercased()
    return value.isEmpty || value == "0" ? nil : value
}
func subjectNameKey(_ name: String) -> String { cleanSubjectName(name).lowercased() }

private struct SubjectEntry { var name: String; var id: String?; var grade: Grade? = nil }

/// Aliases are merged only by explicit identity or exact normalised names, never fuzzy similarity.
private func groupSubjects(_ entries: [SubjectEntry]) -> [SubjectGrades] {
    let candidates = entries.map { SubjectEntry(name: cleanSubjectName($0.name), id: normalisedSubjectId($0.id), grade: $0.grade) }
        .filter { !$0.name.isEmpty }
    var parents = Array(candidates.indices)
    func root(_ index: Int) -> Int {
        var r = index
        while parents[r] != r { parents[r] = parents[parents[r]]; r = parents[r] }
        return r
    }
    func merge(_ a: Int, _ b: Int) {
        let x = root(a), y = root(b)
        parents[max(x, y)] = min(x, y)
    }
    var names: [String: Int] = [:], ids: [String: Int] = [:]
    for (index, entry) in candidates.enumerated() {
        let key = entry.name.lowercased()
        if let other = names[key] { merge(index, other) } else { names[key] = index }
        if let id = entry.id { if let other = ids[id] { merge(index, other) } else { ids[id] = index } }
    }
    var order: [Int] = [], groups: [Int: [Int]] = [:]
    for i in candidates.indices {
        let r = root(i)
        if groups[r] == nil { order.append(r) }
        groups[r, default: []].append(i)
    }
    return order.map { r in
        let indices = groups[r]!
        return SubjectGrades(name: candidates[indices[0]].name, grades: indices.compactMap { candidates[$0].grade })
    }
}

extension SchoolData {
    /// DKT subject names take precedence; timetable events without subjects stay out.
    func gradeSummaries() -> [SubjectGrades] {
        groupSubjects(subjects.map { SubjectEntry(name: $0.name, id: $0.id) } +
                      grades.map { SubjectEntry(name: $0.subject, id: $0.subjectId, grade: $0) } +
                      lessons.filter(\.hasSubject).map { SubjectEntry(name: $0.subject, id: $0.subjectId) })
    }
    func annualAverage() -> Double? { annualAverageOfSubjects(gradeSummaries()) }
}

func annualAverageOfSubjects(_ subjects: [SubjectGrades]) -> Double? {
    let values = subjects.compactMap { average($0.grades) }
    return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
}

/// Half-up rounding to two decimals, used for both display and the scholarship band.
func annualAverage(_ grades: [Grade]) -> Double? {
    annualAverageOfSubjects(groupSubjects(grades.map { SubjectEntry(name: $0.subject, id: $0.subjectId, grade: $0) }))
}

func roundedGradeAverage(_ value: Double) -> Double {
    (NSDecimalNumber(value: value).rounding(accordingToBehavior:
        NSDecimalNumberHandler(roundingMode: .plain, scale: 2, raiseOnExactness: false, raiseOnOverflow: false,
                               raiseOnUnderflow: false, raiseOnDivideByZero: false))).doubleValue
}

/// Monthly technikum scholarship estimate (Szkr. 170–171. §); not an eligibility decision.
func technikumScholarshipEstimate(_ average: Double?) -> Int? {
    guard let average, average.isFinite, (2.0...5.0).contains(average) else { return nil }
    let r = roundedGradeAverage(average)
    if r >= 4.5 { return 59_000 }
    if r >= 4.0 { return 42_000 }
    if r >= 3.0 { return 25_000 }
    return 8_000
}

struct SimulatedGrade: Hashable, Codable { let subject: String; let value: Int; var weight: Int = 100 }

func simulatedSubjects(_ data: SchoolData, _ extras: [SimulatedGrade]) -> [SubjectGrades] {
    data.gradeSummaries().map { group in
        var copy = group
        copy.grades += extras.filter { $0.subject == group.name }.enumerated().map { i, g in
            Grade(id: "simulation-\(i)", subject: group.name, value: "\(g.value)", number: g.value, weight: g.weight,
                  date: "", topic: "Próbajegy", teacher: "", type: "EvkoziJegyErtekeles")
        }
        return copy
    }
}

/// Nil means the target cannot be reached with the given future grade.
func gradesNeeded(_ grades: [Grade], target: Double, futureGrade: Int, weight: Int) -> Int? {
    guard (1.0...5.0).contains(target), (1...5).contains(futureGrade), weight > 0 else { return nil }
    let valid = grades.filter { $0.number != nil && $0.weight > 0 && $0.valueType == "Osztalyzat" }
    let total = valid.reduce(0.0) { $0 + Double($1.weight) }
    let sum = valid.reduce(0.0) { $0 + Double($1.number!) * Double($1.weight) }
    if total > 0 && sum / total >= target { return 0 }
    if Double(futureGrade) < target || (Double(futureGrade) == target && total > 0) { return nil }
    if total == 0 { return 1 }
    return max(1, Int(ceil((target * total - sum) / (Double(weight) * (Double(futureGrade) - target)))))
}

enum SchoolDayStatus { case noClasses, finished, upcoming, ongoing }
struct SchoolDayInfo { let status: SchoolDayStatus; let next: Lesson?; let lessons: [Lesson] }

func schoolDay(_ lessons: [Lesson], now: Date) -> SchoolDayInfo {
    let today = lessons.filter { $0.hasSubject && $0.state != "Elmaradt" && $0.day == Day(now) }.sorted { $0.start < $1.start }
    let ongoing = today.first { $0.start <= now && $0.end > now }
    let upcoming = today.first { $0.start > now }
    let status: SchoolDayStatus = today.isEmpty ? .noClasses : ongoing != nil ? .ongoing : upcoming != nil ? .upcoming : .finished
    return SchoolDayInfo(status: status, next: ongoing ?? upcoming, lessons: today)
}

struct LessonAssignments { let linkedHomework: [SchoolTask]; let dueThatDay: [SchoolTask]; let missingLinkedHomework: Bool }

/// An explicit KRÉTA homework link takes precedence; due-day matches are listed separately.
func assignmentsForLesson(_ lesson: Lesson, tasks: [SchoolTask]) -> LessonAssignments {
    guard lesson.hasSubject else { return LessonAssignments(linkedHomework: [], dueThatDay: [], missingLinkedHomework: false) }
    let linked = tasks.filter { $0.kind == "Házi feladat" && lesson.homeworkId != nil && $0.taskId == lesson.homeworkId }
    let due = tasks.filter { task in
        let a = normalisedSubjectId(lesson.subjectId), b = normalisedSubjectId(task.subjectId)
        let same: Bool
        if let a, let b { same = a == b } else {
            let k = subjectNameKey(lesson.subject); same = !k.isEmpty && k == subjectNameKey(task.subject)
        }
        return ["Házi feladat", "Dolgozat"].contains(task.kind) && task.date == lesson.day.description && same && !linked.contains(task)
    }
    return LessonAssignments(linkedHomework: linked.distinct(), dueThatDay: due.distinct(),
                             missingLinkedHomework: lesson.homeworkId != nil && linked.isEmpty)
}

/// "Holnapra" for homework and tests due tomorrow, "Mára" for today.
func dueLabel(_ task: SchoolTask, today: Day) -> String? {
    guard task.kind == "Házi feladat" || task.kind == "Dolgozat", let date = Day(string: task.date) else { return nil }
    if date == today.adding(days: 1) { return "Holnapra" }
    if date == today { return "Mára" }
    return nil
}

enum GradeCelebrations {
    /// Only fives from the last week are worth a celebration.
    static func isFresh(_ grade: Grade, today: Day) -> Bool {
        guard grade.number == 5, let d = Day(string: grade.date) else { return false }
        return (0...7).contains(d.days(until: today))
    }
    /// New fives since the last check; `seen == nil` on first run records without confetti.
    static func newFives(_ grades: [Grade], seen: Set<String>?, today: Day) -> ([Grade], Set<String>) {
        let fives = grades.filter { $0.number == 5 && !$0.id.isEmpty }
        let ids = Set(fives.map(\.id))
        guard let seen else { return ([], ids) }
        return (fives.filter { !seen.contains($0.id) && isFresh($0, today: today) }, ids)
    }
}

/// Only previously fetched days can generate changes; the first fetch establishes a baseline.
func timetableChanges(old: [Lesson], fresh: [Lesson], covered: (Day) -> Bool, at: Int64) -> [LessonChange] {
    var remaining = old.filter(\.hasSubject)
    var changes: [LessonChange] = []
    func add(_ lesson: Lesson, _ detail: String) {
        changes.append(LessonChange(id: "\(lesson.id):\(at):\(detail)", subject: lesson.subject, date: lesson.day.description, details: detail, detectedAt: at))
    }
    func t(_ d: Date) -> String { SchoolTime.time(d) }
    for lesson in fresh where lesson.hasSubject {
        let index = remaining.firstIndex { $0.id == lesson.id } ?? remaining.firstIndex { $0.start == lesson.start && $0.subject == lesson.subject }
        let previous = index.map { remaining[$0] }
        if let index { remaining.remove(at: index) }
        if !covered(lesson.day) && (previous == nil || !covered(previous!.day)) { continue }
        guard let previous else { add(lesson, "Új tanóra · \(t(lesson.start))–\(t(lesson.end))"); continue }
        var details: [String] = []
        if previous.subject != lesson.subject { details.append("Tantárgy: \(previous.subject) → \(lesson.subject)") }
        if previous.start != lesson.start || previous.end != lesson.end {
            details.append("Időpont: \(previous.day) \(t(previous.start))–\(t(previous.end)) → \(lesson.day) \(t(lesson.start))–\(t(lesson.end))")
        }
        if previous.room != lesson.room { details.append("Terem: \(previous.room.ifBlank("—")) → \(lesson.room.ifBlank("—"))") }
        if previous.teacher != lesson.teacher { details.append("Tanár: \(previous.teacher.ifBlank("—")) → \(lesson.teacher.ifBlank("—"))") }
        if previous.state != lesson.state { details.append("Állapot: \(previous.state.ifBlank("Megtartva")) → \(lesson.state.ifBlank("Megtartva"))") }
        if !details.isEmpty { add(lesson, details.joined(separator: "\n")) }
    }
    for lesson in remaining where covered(lesson.day) { add(lesson, "Kimaradt a friss órarendből · \(t(lesson.start))") }
    return changes
}
