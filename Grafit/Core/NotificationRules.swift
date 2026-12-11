import Foundation

enum SchoolEventKind: String, CaseIterable, Identifiable {
    case Grade, BadGrade, Homework, Test, LoggedLesson
    var id: String { rawValue }
    var label: String {
        switch self { case .Grade: "Új jegy"; case .BadGrade: "Gyengébb jegy"; case .Homework: "Házi feladat"
        case .Test: "Bejelentett dolgozat"; case .LoggedLesson: "Naplózott óra" }
    }
    var defaultTitle: String {
        switch self { case .Grade: "Új jegy érkezett"; case .BadGrade: "Új gyengébb jegy"; case .Homework: "Új házi feladat"
        case .Test: "Új dolgozat"; case .LoggedLesson: "Új naplózott óra" }
    }
    var defaultMessage: String {
        switch self {
        case .Grade: "{tantargy}: {jegy} · {tema}"
        case .BadGrade: "{tantargy}: {jegy}. A következő sikerülhet jobban!"
        case .Homework: "{tantargy}: {feladat} · Határidő: {datum}"
        case .Test: "{tantargy}: {feladat} · {datum}"
        case .LoggedLesson: "{tantargy}: {tema} · {datum}"
        }
    }
}

struct NotificationOptions: Equatable {
    var enabled = false
    var categories: Set<SchoolEventKind> = Set(SchoolEventKind.allCases)
    var badGradeThreshold = 2
    var titles: [SchoolEventKind: String] = [:]
    var messages: [SchoolEventKind: String] = [:]
    var liveLesson = false
    var livePromoted = true
    var liveProgress = true
    var liveColor = 0
    var liveTitle = "{tantargy}"
    var liveMessage = "{terem} · {tanar}"

    func title(_ kind: SchoolEventKind) -> String { titles[kind] ?? kind.defaultTitle }
    func message(_ kind: SchoolEventKind) -> String { messages[kind] ?? kind.defaultMessage }

    func json() -> String {
        var t: JSON = [:], m: JSON = [:]
        for (k, v) in titles { t[k.rawValue] = v }
        for (k, v) in messages { m[k.rawValue] = v }
        return JSONText.string(["enabled": enabled, "categories": categories.map(\.rawValue).sorted(), "badGradeThreshold": badGradeThreshold,
                                "titles": t, "messages": m, "liveLesson": liveLesson, "livePromoted": livePromoted, "liveProgress": liveProgress,
                                "liveColor": liveColor, "liveTitle": liveTitle, "liveMessage": liveMessage] as JSON)
    }
    static func parse(_ value: String?) -> NotificationOptions {
        guard let value, let j = JSONText.parseObject(value) else { return NotificationOptions() }
        var o = NotificationOptions()
        o.enabled = j.bool("enabled")
        if let names = j["categories"] as? [String] { o.categories = Set(names.compactMap(SchoolEventKind.init(rawValue:))) }
        o.badGradeThreshold = min(max(j.int("badGradeThreshold", 2), 1), 4)
        func templates(_ key: String) -> [SchoolEventKind: String] {
            var r: [SchoolEventKind: String] = [:]
            for kind in SchoolEventKind.allCases { if let v = j.object(key)?.text(kind.rawValue), !v.isBlank { r[kind] = String(v.prefix(500)) } }
            return r
        }
        o.titles = templates("titles"); o.messages = templates("messages")
        o.liveLesson = j.bool("liveLesson"); o.livePromoted = j.bool("livePromoted", true); o.liveProgress = j.bool("liveProgress", true)
        o.liveColor = min(max(j.int("liveColor"), 0), 2)
        o.liveTitle = String(j.text("liveTitle", "{tantargy}").prefix(120))
        o.liveMessage = String(j.text("liveMessage", "{terem} · {tanar}").prefix(500))
        return o
    }
}

/// Literal, single-pass substitution: data cannot inject other placeholders.
func renderNotification(_ template: String, _ values: [String: String]) -> String {
    guard let regex = try? NSRegularExpression(pattern: "\\{([a-z]+)\\}") else { return template }
    let ns = template as NSString
    var result = "", cursor = 0
    for match in regex.matches(in: template, range: NSRange(location: 0, length: ns.length)) {
        result += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
        let name = ns.substring(with: match.range(at: 1))
        result += values[name] ?? ns.substring(with: match.range)
        cursor = match.range.location + match.range.length
    }
    result += ns.substring(from: cursor)
    return String(result.prefix(1000))
}

struct SchoolEvent: Hashable { let id: String; let kind: SchoolEventKind; let values: [String: String] }

/// Only explicit logged states count; cancelled and ordinary scheduled lessons never notify.
func isLoggedLesson(_ row: JSON) -> Bool {
    let state = searchKey(row.object("Allapot")?.text("Nev") ?? "")
    return !(row.object("Tantargy")?.text("Nev") ?? "").isBlank &&
        (row.bool("IsNaplozott") || row.bool("Naplozott") || state == "naplozott")
}

/// Only IDs are persisted, in the encrypted account store. The first response is a silent baseline.
final class NotificationTracker: @unchecked Sendable {
    private let store: StringStore
    private let lock = NSLock()
    init(_ store: StringStore) { self.store = store }

    func reset() { try? store.write("notification_seen", "{}") }

    func update(_ key: String, _ rows: [JSON], _ options: NotificationOptions) -> [SchoolEvent] {
        lock.lock(); defer { lock.unlock() }
        var state = store.read("notification_seen").flatMap(JSONText.parseObject) ?? [:]
        let previous = state[key] as? [String]
        let seen = Set(previous ?? [])
        var records: [(String, JSON)] = []
        var ids = Set<String>()
        for row in rows where key != "loggedLessons" || isLoggedLesson(row) {
            let uid = row.text("Uid"); if ids.insert(uid).inserted { records.append((uid, row)) }
        }
        var events: [SchoolEvent] = []
        if previous != nil && options.enabled {
            for (id, j) in records where !seen.contains(id) {
                let event: SchoolEvent
                switch key {
                case "loggedLessons":
                    guard let lesson = try? Lesson.parse(j) else { continue }
                    event = SchoolEvent(id: id, kind: .LoggedLesson, values: ["tantargy": lesson.subject, "tema": lesson.topic,
                                                                              "tanar": lesson.teacher, "datum": lesson.day.description])
                case "grades":
                    let g = Grade.parse(j)
                    let bad = g.number != nil && g.number! <= options.badGradeThreshold && g.valueType == "Osztalyzat"
                    event = SchoolEvent(id: id, kind: bad ? .BadGrade : .Grade, values: ["tantargy": g.subject, "jegy": g.value,
                                                                                         "tema": g.topic, "tanar": g.teacher, "datum": g.date])
                default:
                    let t = key == "homework" ? SchoolTask.homework(j) : SchoolTask.exam(j)
                    event = SchoolEvent(id: id, kind: key == "homework" ? .Homework : .Test,
                                        values: ["tantargy": t.subject, "feladat": t.plainText, "tema": t.plainText, "datum": t.date])
                }
                if options.categories.contains(event.kind) { events.append(event) }
            }
        }
        state[key] = Array(seen.union(ids))
        try? store.write("notification_seen", JSONText.string(state))
        return events
    }
}
