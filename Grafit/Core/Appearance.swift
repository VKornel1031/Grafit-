import Foundation

/// Every Android appearance option, stored per account with the same JSON keys.
struct Appearance: Equatable {
    var mode = "system"
    var color = 0
    var dynamic = false            // Material You has no iOS equivalent; kept for data compatibility
    var compact = false
    var hideGrades = false
    var showGrades = true
    var showAbsences = true
    var radius: Double = 24
    var refreshRate = 120
    var pillToolbar = false
    var pillNavigation = false
    var navigationLabels = true
    var cardStyle = "outlined"
    var textScale: Double = 1
    var fontFamily = "sans"
    var pureBlack = false
    var haptics = true
    var homeMetrics = true
    var homeGrades = true
    var homeTasks = true
    var homeTimetable = true
    var customCss = ""
    var christmas = false
    var snow = true
    var subjectColors = true
    var subjectColorMap: [String: Int] = [:]
    var celebrations = true

    /// CSS tokens override the matching controls, as on Android.
    func resolveCss() -> Appearance {
        let t = ThemeCss.tokens(customCss)
        var a = self
        if let r = t["radius"], let v = Double(r.replacingOccurrences(of: "px", with: "")) { a.radius = v }
        if let s = t["font-scale"], let v = Double(s) { a.textScale = v }
        if let f = t["font-family"] { a.fontFamily = f }
        if let v = t["toolbar"] { a.pillToolbar = v == "pill" }
        if let v = t["navigation"] { a.pillNavigation = v == "pill" }
        if let v = t["card-style"] { a.cardStyle = v }
        return a
    }

    /// Keeps CSS tokens in step when a control that the CSS also sets is changed.
    func syncCssControls(_ previous: Appearance) -> Appearance {
        guard customCss == previous.customCss, var tokens = try? ThemeCss.parse(customCss) else { return self }
        func update(_ name: String, _ changed: Bool, _ value: String) {
            if changed, let i = tokens.firstIndex(where: { $0.0 == name }) { tokens[i].1 = value }
        }
        update("radius", radius != previous.radius, "\(Self.number(radius))px")
        update("font-scale", textScale != previous.textScale, Self.number(textScale))
        update("font-family", fontFamily != previous.fontFamily, fontFamily)
        update("toolbar", pillToolbar != previous.pillToolbar, pillToolbar ? "pill" : "standard")
        update("navigation", pillNavigation != previous.pillNavigation, pillNavigation ? "pill" : "standard")
        update("card-style", cardStyle != previous.cardStyle, cardStyle)
        var copy = self; copy.customCss = ThemeCss.format(tokens); return copy
    }
    private static func number(_ v: Double) -> String { v == v.rounded() ? String(format: "%.1f", v) : String(v) }

    func json() -> String {
        JSONText.string(["mode": mode, "color": color, "dynamic": dynamic, "compact": compact, "hide": hideGrades,
            "grades": showGrades, "absences": showAbsences, "radius": radius, "refreshRate": refreshRate, "pillToolbar": pillToolbar,
            "pillNavigation": pillNavigation, "navigationLabels": navigationLabels, "cardStyle": cardStyle, "textScale": textScale,
            "fontFamily": fontFamily, "pureBlack": pureBlack, "haptics": haptics, "homeMetrics": homeMetrics, "homeGrades": homeGrades,
            "homeTasks": homeTasks, "homeTimetable": homeTimetable, "customCss": customCss, "christmas": christmas, "snow": snow,
            "subjectColors": subjectColors, "subjectColorMap": subjectColorMap, "celebrations": celebrations] as JSON)
    }

    static func parse(_ raw: String?) -> Appearance {
        guard let raw, let j = JSONText.parseObject(raw) else { return Appearance() }
        var a = Appearance()
        a.mode = ["system", "light", "dark"].contains(j.text("mode", "system")) ? j.text("mode", "system") : "system"
        a.color = min(max(j.int("color", 0), 0), 6)
        a.dynamic = j.bool("dynamic", false)
        a.compact = j.bool("compact"); a.hideGrades = j.bool("hide")
        a.showGrades = j.bool("grades", true); a.showAbsences = j.bool("absences", true)
        let r = j.double("radius", 24); a.radius = r.isFinite ? min(max(r, 0), 40) : 24
        a.refreshRate = j.int("refreshRate", 120) == 60 ? 60 : 120
        a.pillToolbar = j.bool("pillToolbar"); a.pillNavigation = j.bool("pillNavigation")
        a.navigationLabels = j.bool("navigationLabels", true)
        a.cardStyle = ["filled", "outlined", "elevated"].contains(j.text("cardStyle", "outlined")) ? j.text("cardStyle", "outlined") : "outlined"
        let s = j.double("textScale", 1); a.textScale = s.isFinite ? min(max(s, 0.85), 1.3) : 1
        a.fontFamily = ["sans", "serif", "mono"].contains(j.text("fontFamily", "sans")) ? j.text("fontFamily", "sans") : "sans"
        a.pureBlack = j.bool("pureBlack"); a.haptics = j.bool("haptics", true)
        a.homeMetrics = j.bool("homeMetrics", true); a.homeGrades = j.bool("homeGrades", true)
        a.homeTasks = j.bool("homeTasks", true); a.homeTimetable = j.bool("homeTimetable", true)
        let css = j.text("customCss"); a.customCss = (try? ThemeCss.parse(css)) != nil ? css : ""
        a.christmas = j.bool("christmas"); a.snow = j.bool("snow", true)
        a.subjectColors = j.bool("subjectColors", true)
        if let map = j.object("subjectColorMap") {
            for (k, v) in map.prefix(200) { if let n = (v as? NSNumber)?.intValue, (0..<12).contains(n) { a.subjectColorMap[String(k.prefix(80))] = n } }
        }
        a.celebrations = j.bool("celebrations", true)
        return a
    }
}

struct LocalProfile: Equatable {
    var displayName = ""
    var photo: String? = nil     // base64 JPEG, bounded size
    func json() -> String { JSONText.string(["displayName": displayName, "photo": photo ?? NSNull()] as JSON) }
    static func parse(_ raw: String?) -> LocalProfile {
        guard let raw, let j = JSONText.parseObject(raw) else { return LocalProfile() }
        return LocalProfile(displayName: j.text("displayName"), photo: j.text("photo").nilIfBlank)
    }
}

/// Per-account local records (appearance, profile, study, notifications, extras). Never sent anywhere.
final class LocalStore: @unchecked Sendable {
    let study: StringStore, profiles: StringStore, extras: StringStore, device: StringStore
    init() {
        study = SecureStore("grafit_study"); profiles = SecureStore("grafit_profiles")
        extras = SecureStore("grafit_school_extras"); device = SecureStore("grafit_device")
    }
    func readStudy(_ a: String) -> StudyState { StudyState.parse(study.read(accountHash(a))) }
    func saveStudy(_ a: String, _ s: StudyState) { try? study.write(accountHash(a), s.json()) }
    func appearance(_ a: String) -> Appearance? { study.read("appearance:" + accountHash(a)).map { Appearance.parse($0).resolveCss() } }
    func saveAppearance(_ a: String, _ v: Appearance) { try? study.write("appearance:" + accountHash(a), v.json()) }
    func notifications(_ a: String) -> NotificationOptions? { study.read("notifications:" + accountHash(a)).map(NotificationOptions.parse) }
    func saveNotifications(_ a: String, _ v: NotificationOptions) { try? study.write("notifications:" + accountHash(a), v.json()) }
    func profile(_ a: String) -> LocalProfile { LocalProfile.parse(profiles.read(accountHash(a))) }
    func saveProfile(_ a: String, _ p: LocalProfile) { try? profiles.write(accountHash(a), p.json()) }
    func readExtras(_ a: String) -> SchoolExtras { SchoolExtras.parse(extras.read(accountHash(a))) }
    func saveExtras(_ a: String, _ e: SchoolExtras) { try? extras.write(accountHash(a), e.json()) }
    func seenFives() -> Set<String>? { device.read("celebrations").flatMap { (try? JSONText.parseAny($0)) as? [String] }.map(Set.init) }
    func saveSeenFives(_ ids: Set<String>) { try? device.write("celebrations", JSONText.string(Array(ids))) }
}

enum BuildInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "4.0.0" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "35" }
    #if DEVELOPER_BETA
    static let developerBeta = true
    #else
    static let developerBeta = false
    #endif
    /// The About badge text, "Developer version" in the 4.0.0 developer build.
    static var channelLabel: String { Bundle.main.object(forInfoDictionaryKey: "GrafitBuildChannel") as? String ?? "Developer version" }
}
