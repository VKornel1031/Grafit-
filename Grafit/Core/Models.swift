import Foundation

struct Grade: Identifiable, Hashable {
    let id: String
    let subject: String
    let value: String
    let number: Int?
    let weight: Int
    let date: String
    let topic: String
    let teacher: String
    let type: String
    var valueType: String = "Osztalyzat"
    var subjectId: String? = nil

    static func parse(_ j: JSON) -> Grade {
        let number: Int? = j.isNull("SzamErtek") ? nil : { let n = j.int("SzamErtek"); return (1...5).contains(n) ? n : nil }()
        return Grade(id: j.text("Uid"), subject: j.subject(), value: j.text("SzamErtek", j.text("SzovegesErtek")),
                     number: number, weight: j.int("SulySzazalekErteke", 0), date: String(j.text("KeszitesDatuma").prefix(10)),
                     topic: j.text("Tema"), teacher: j.text("ErtekeloTanarNeve"), type: j.object("Tipus")?.text("Nev") ?? "",
                     valueType: j.object("ErtekFajta")?.text("Nev") ?? "",
                     subjectId: j.object("Tantargy")?.text("Uid").nilIfBlank)
    }
}

/// Weighted average of numeric, positively weighted grades.
func average(_ grades: [Grade]) -> Double? {
    let numeric = grades.filter { $0.number != nil && $0.weight > 0 && $0.valueType == "Osztalyzat" }
    let total = numeric.reduce(0.0) { $0 + Double($1.weight) }
    if total == 0 { return nil }
    return numeric.reduce(0.0) { $0 + Double($1.number!) * Double($1.weight) } / total
}

struct Lesson: Identifiable, Hashable {
    let id: String
    let subject: String
    let start: Date
    let end: Date
    let room: String
    let teacher: String
    let topic: String
    let state: String
    var hasSubject: Bool = true
    var subjectId: String? = nil
    var homeworkId: String? = nil

    var day: Day { Day(start) }

    static func parse(_ j: JSON) throws -> Lesson {
        guard let start = SchoolTime.parse(j.text("KezdetIdopont")), let end = SchoolTime.parse(j.text("VegIdopont")) else {
            throw InvalidData("Érvénytelen órarendi időpont.")
        }
        return Lesson(id: j.text("Uid"), subject: j.subject(), start: start, end: end, room: j.text("TeremNeve"),
                      teacher: j.text("HelyettesTanarNeve", j.text("TanarNeve")), topic: j.text("Tema"),
                      state: j.object("Allapot")?.text("Nev") ?? "",
                      hasSubject: !(j.object("Tantargy")?.text("Nev") ?? "").trimmingCharacters(in: .whitespaces).isEmpty,
                      subjectId: j.object("Tantargy")?.text("Uid").nilIfBlank,
                      homeworkId: j.text("HaziFeladatUid").nilIfBlank)
    }
}

struct Absence: Hashable {
    let subject: String
    let date: String
    let state: String
    let minutes: Int
    static func parse(_ j: JSON) -> Absence {
        Absence(subject: j.subject(), date: taskDate(j.text("Datum")), state: j.text("IgazolasAllapota"), minutes: j.int("KesesPercben"))
    }
}

struct SchoolSubject: Hashable { let name: String; var id: String? = nil }

/// The day part of a KRÉTA timestamp, in Budapest time.
func taskDate(_ value: String) -> String {
    if let date = SchoolTime.parse(value) { return Day(date).description }
    return String(value.prefix(10))
}

struct SchoolTask: Hashable, Identifiable {
    let subject: String
    let kind: String
    let text: String
    let date: String
    var taskId: String = ""
    var subjectId: String? = nil
    var teacher: String = ""
    var assignedDate: String = ""

    var id: String { "\(kind)|\(taskId)|\(subject)|\(date)|\(text.hashValue)" }

    static func parse(_ j: JSON) -> SchoolTask {
        SchoolTask(subject: j.text("subject"), kind: j.text("kind"), text: j.text("text"), date: j.text("date"),
                   taskId: j.text("id"), subjectId: j.text("subjectId").nilIfBlank, teacher: j.text("teacher"), assignedDate: j.text("assignedDate"))
    }
    static func homework(_ j: JSON) -> SchoolTask {
        SchoolTask(subject: j.subject(), kind: "Házi feladat", text: j.text("Szoveg"), date: taskDate(j.text("HataridoDatuma")),
                   taskId: j.text("Uid"), subjectId: j.object("Tantargy")?.text("Uid").nilIfBlank,
                   teacher: j.text("RogzitoTanarNeve"), assignedDate: taskDate(j.text("FeladasDatuma")))
    }
    static func exam(_ j: JSON) -> SchoolTask {
        SchoolTask(subject: j.subject(), kind: "Dolgozat", text: j.text("Temaja"), date: taskDate(j.text("Datum")),
                   taskId: j.text("Uid"), subjectId: j.object("Tantargy")?.text("Uid").nilIfBlank, teacher: j.text("RogzitoTanarNeve"))
    }
    static func note(_ j: JSON) -> SchoolTask {
        SchoolTask(subject: j.text("Cim"), kind: "Feljegyzés", text: j.text("Tartalom").ifBlank(j.text("TartalomFormazott")),
                   date: taskDate(j.text("Datum")), taskId: j.text("Uid"), teacher: j.text("KeszitoTanarNeve"))
    }
    static func notice(_ j: JSON) -> SchoolTask {
        SchoolTask(subject: j.text("Cim"), kind: "Faliújság", text: j.text("TartalomText").ifBlank(j.text("Tartalom")),
                   date: taskDate(j.text("ErvenyessegKezdete")), taskId: j.text("Uid"), teacher: j.text("RogzitoNeve"))
    }
    func json() -> JSON {
        ["subject": subject, "kind": kind, "text": text, "date": date, "id": taskId,
         "subjectId": subjectId ?? NSNull(), "teacher": teacher, "assignedDate": assignedDate]
    }
    /// Plain text of KRÉTA's HTML content.
    var plainText: String { text.strippingHTML }
}

struct LessonChange: Hashable, Identifiable {
    let id: String
    let subject: String
    let date: String
    let details: String
    let detectedAt: Int64
    func json() -> JSON { ["id": id, "subject": subject, "date": date, "details": details, "detectedAt": NSNumber(value: detectedAt)] }
    static func parse(_ j: JSON) -> LessonChange {
        LessonChange(id: j.text("id"), subject: j.text("subject"), date: j.text("date"), details: j.text("details"), detectedAt: j.int64("detectedAt"))
    }
}

struct SchoolData {
    let student: String
    let school: String
    let grades: [Grade]
    let lessons: [Lesson]
    let absences: [Absence]
    var syncedAt: Int64 = Clock.millis()
    var tasks: [SchoolTask] = []
    var subjects: [SchoolSubject] = []
    var lessonChanges: [LessonChange] = []

    /// Nil until the student record has been downloaded, as on Android.
    static func parse(_ j: JSON) -> SchoolData? {
        guard let student = j.object("student") else { return nil }
        let lessons = j.objects("lessons").compactMap { try? Lesson.parse($0) }.sorted { $0.start < $1.start }
        let subjects = j.objects("subjects").filter { $0.int("tipusId", 0) == 0 }
            .map { SchoolSubject(name: $0.text("tantargyNev").trimmingCharacters(in: .whitespacesAndNewlines), id: $0.text("tantargyId").nilIfBlank) }
            .filter { !$0.name.isEmpty }.distinct()
        return SchoolData(student: student.text("Nev"), school: student.text("IntezmenyNev"),
                          grades: j.objects("grades").map(Grade.parse), lessons: lessons,
                          absences: j.objects("absences").map(Absence.parse), syncedAt: j.int64("syncedAt"),
                          tasks: j.objects("tasks").map(SchoolTask.parse), subjects: subjects,
                          lessonChanges: j.objects("lessonChanges").map(LessonChange.parse))
    }

    static func demo() -> SchoolData {
        let subjects = ["Matematika", "Magyar irodalom", "Történelem", "Angol nyelv", "Informatika"]
        let date = Day.today
        var grades: [Grade] = []
        for (i, s) in subjects.enumerated() {
            for (n, v) in [5, 4, 5].enumerated() {
                grades.append(Grade(id: "\(i)-\(n)", subject: s, value: "\(v)", number: v, weight: 100,
                                    date: date.adding(days: -(i + n)).description, topic: "Témazáró dolgozat",
                                    teacher: "Minta tanár", type: "EvkoziJegyErtekeles"))
            }
        }
        var lessons: [Lesson] = []
        for offset in -7...14 {
            let d = date.adding(days: offset)
            if d.weekday > 5 { continue }
            for (i, s) in subjects.enumerated() {
                lessons.append(Lesson(id: "\(d)-\(i)", subject: s, start: d.at(hour: 8 + i), end: d.at(hour: 8 + i, minute: 45),
                                      room: "\(102 + i). terem", teacher: "Minta tanár", topic: "Ismétlés és gyakorlás", state: "Megtartott"))
            }
        }
        return SchoolData(student: "Kiss Alex", school: "Grafit Bemutató Gimnázium", grades: grades, lessons: lessons,
                          absences: [Absence(subject: "Matematika", date: date.adding(days: -3).description, state: "Igazolt", minutes: 0)],
                          tasks: [SchoolTask(subject: "Matematika", kind: "Házi feladat", text: "Tankönyv 42. oldal, 1–5. feladat.", date: date.adding(days: 1).description),
                                  SchoolTask(subject: "Történelem", kind: "Dolgozat", text: "A reformkor", date: date.adding(days: 2).description)])
    }
}

extension String {
    var nilIfBlank: String? { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self }
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    func ifBlank(_ fallback: @autoclosure () -> String) -> String { isBlank ? fallback() : self }

    /// A small, dependency-free HTML to text conversion for KRÉTA messages.
    var strippingHTML: String {
        var s = self
        for tag in ["<br>", "<br/>", "<br />", "</p>", "</div>", "</li>"] {
            s = s.replacingOccurrences(of: tag, with: "\n", options: .caseInsensitive)
        }
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities = ["&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&apos;": "'"]
        for (k, v) in entities { s = s.replacingOccurrences(of: k, with: v) }
        s = s.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
