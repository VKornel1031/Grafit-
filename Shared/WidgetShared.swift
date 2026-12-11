import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Shared between the app and the widget extension through the App Group.
enum SharedConfig {
    static let appGroup = "group.hu.grafit"
    static var containerURL: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) }
    static var snapshotURL: URL? { containerURL?.appendingPathComponent("widget-snapshot.json") }
}

/// Only what the widgets show; written by the app after every sync or change.
struct WidgetSnapshot: Codable {
    struct LessonRow: Codable { let subject: String; let room: String; let teacher: String; let start: Date; let end: Date }
    struct Line: Codable { let date: String; let text: String }
    var signedIn: Bool
    var primaryHex: String?
    var lessons: [LessonRow]
    var tasks: [Line]
    var grades: [String]
    var gradesHidden: Bool
    var generatedAt: Date

    static func load() -> WidgetSnapshot? {
        guard let url = SharedConfig.snapshotURL, let data = try? Data(contentsOf: url) else { return nil }
        let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970
        return try? d.decode(WidgetSnapshot.self, from: data)
    }
    func save() {
        guard let url = SharedConfig.snapshotURL else { return }
        let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970
        if let data = try? e.encode(self) { try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
}

#if canImport(ActivityKit)
/// Live Activity for the ongoing lesson (the iOS counterpart of Android's live countdown notification).
@available(iOS 16.1, *)
struct LessonActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var message: String
        var start: Date
        var end: Date
        var showProgress: Bool
        var color: Int
    }
    var lessonId: String
}
#endif
