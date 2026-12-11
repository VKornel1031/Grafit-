import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
    /// `#RGB` or `#RRGGBB`, as accepted by the theme CSS.
    init?(css: String) {
        var h = css.hasPrefix("#") ? String(css.dropFirst()) : css
        if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        self.init(hex: v)
    }
    var rgba: (Double, Double, Double, Double) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b), Double(a))
    }
    func lerp(_ other: Color, _ t: Double) -> Color {
        let a = rgba, b = other.rgba
        return Color(.sRGB, red: a.0 + (b.0 - a.0) * t, green: a.1 + (b.1 - a.1) * t, blue: a.2 + (b.2 - a.2) * t, opacity: a.3 + (b.3 - a.3) * t)
    }
    var luminance: Double {
        func lin(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let c = rgba; return 0.2126 * lin(c.0) + 0.7152 * lin(c.1) + 0.0722 * lin(c.2)
    }
    var contrast: Color { luminance > 0.179 ? .black : .white }
    var hexString: String {
        let c = rgba
        return String(format: "#%02X%02X%02X", Int((c.0 * 255).rounded()), Int((c.1 * 255).rounded()), Int((c.2 * 255).rounded()))
    }
}

/// Material 3 colour roles, as used by the Android app.
struct Palette {
    var primary, onPrimary, primaryContainer, onPrimaryContainer: Color
    var secondary, onSecondary, secondaryContainer, onSecondaryContainer: Color
    var tertiary, onTertiary, tertiaryContainer, onTertiaryContainer: Color
    var background, onBackground, surface, onSurface, surfaceVariant, onSurfaceVariant: Color
    var surfaceContainerLow, surfaceContainer, surfaceContainerHigh, surfaceContainerHighest: Color
    var outline, outlineVariant, error, onError, errorContainer, onErrorContainer: Color
    var dark: Bool

    static let seeds: [Color] = [0x506A53, 0x51658F, 0x80547C, 0x99613D, 0x5F6368, 0x006C67, 0x8E4A5E].map { Color(hex: $0) }
    static let seedNames = ["Zsálya", "Kék", "Mályva", "Agyag", "Grafit", "Türkiz", "Bordó"]

    static func baseline(dark: Bool) -> Palette {
        dark ? Palette(primary: Color(hex: 0xD0BCFF), onPrimary: Color(hex: 0x381E72), primaryContainer: Color(hex: 0x4F378B), onPrimaryContainer: Color(hex: 0xEADDFF),
                       secondary: Color(hex: 0xCCC2DC), onSecondary: Color(hex: 0x332D41), secondaryContainer: Color(hex: 0x4A4458), onSecondaryContainer: Color(hex: 0xE8DEF8),
                       tertiary: Color(hex: 0xEFB8C8), onTertiary: Color(hex: 0x492532), tertiaryContainer: Color(hex: 0x633B48), onTertiaryContainer: Color(hex: 0xFFD8E4),
                       background: Color(hex: 0x141218), onBackground: Color(hex: 0xE6E0E9), surface: Color(hex: 0x141218), onSurface: Color(hex: 0xE6E0E9),
                       surfaceVariant: Color(hex: 0x49454F), onSurfaceVariant: Color(hex: 0xCAC4D0),
                       surfaceContainerLow: Color(hex: 0x1D1B20), surfaceContainer: Color(hex: 0x211F26), surfaceContainerHigh: Color(hex: 0x2B2930), surfaceContainerHighest: Color(hex: 0x36343B),
                       outline: Color(hex: 0x938F99), outlineVariant: Color(hex: 0x49454F), error: Color(hex: 0xF2B8B5), onError: Color(hex: 0x601410),
                       errorContainer: Color(hex: 0x8C1D18), onErrorContainer: Color(hex: 0xF9DEDC), dark: true)
             : Palette(primary: Color(hex: 0x6750A4), onPrimary: .white, primaryContainer: Color(hex: 0xEADDFF), onPrimaryContainer: Color(hex: 0x4F378B),
                       secondary: Color(hex: 0x625B71), onSecondary: .white, secondaryContainer: Color(hex: 0xE8DEF8), onSecondaryContainer: Color(hex: 0x4A4458),
                       tertiary: Color(hex: 0x7D5260), onTertiary: .white, tertiaryContainer: Color(hex: 0xFFD8E4), onTertiaryContainer: Color(hex: 0x633B48),
                       background: Color(hex: 0xFEF7FF), onBackground: Color(hex: 0x1D1B20), surface: Color(hex: 0xFEF7FF), onSurface: Color(hex: 0x1D1B20),
                       surfaceVariant: Color(hex: 0xE7E0EC), onSurfaceVariant: Color(hex: 0x49454F),
                       surfaceContainerLow: Color(hex: 0xF7F2FA), surfaceContainer: Color(hex: 0xF3EDF7), surfaceContainerHigh: Color(hex: 0xECE6F0), surfaceContainerHighest: Color(hex: 0xE6E0E9),
                       outline: Color(hex: 0x79747E), outlineVariant: Color(hex: 0xCAC4D0), error: Color(hex: 0xB3261E), onError: .white,
                       errorContainer: Color(hex: 0xF9DEDC), onErrorContainer: Color(hex: 0x8C1D18), dark: false)
    }

    static func christmas(dark: Bool) -> Palette {
        var p = baseline(dark: dark)
        if dark {
            (p.primary, p.onPrimary, p.primaryContainer, p.onPrimaryContainer) = (Color(hex: 0xFFB4A9), Color(hex: 0x690002), Color(hex: 0x8C1D18), Color(hex: 0xFFDAD5))
            (p.secondary, p.onSecondary, p.secondaryContainer, p.onSecondaryContainer) = (Color(hex: 0xA7D3B0), Color(hex: 0x0F3820), Color(hex: 0x1F5131), Color(hex: 0xC3EFCB))
            (p.tertiary, p.onTertiary, p.tertiaryContainer, p.onTertiaryContainer) = (Color(hex: 0xF2C04E), Color(hex: 0x3F2E00), Color(hex: 0x5C4300), Color(hex: 0xFFDF9E))
            (p.background, p.onBackground, p.surface, p.onSurface) = (Color(hex: 0x1A110F), Color(hex: 0xF1DFDB), Color(hex: 0x1A110F), Color(hex: 0xF1DFDB))
            (p.surfaceVariant, p.onSurfaceVariant) = (Color(hex: 0x534340), Color(hex: 0xD8C2BE))
            (p.surfaceContainerLow, p.surfaceContainer, p.surfaceContainerHigh) = (Color(hex: 0x231917), Color(hex: 0x271D1B), Color(hex: 0x322826))
            (p.outline, p.outlineVariant) = (Color(hex: 0xA08C89), Color(hex: 0x534340))
        } else {
            (p.primary, p.onPrimary, p.primaryContainer, p.onPrimaryContainer) = (Color(hex: 0xB3261E), .white, Color(hex: 0xFFDAD5), Color(hex: 0x410001))
            (p.secondary, p.onSecondary, p.secondaryContainer, p.onSecondaryContainer) = (Color(hex: 0x1E6B3A), .white, Color(hex: 0xC3EFCB), Color(hex: 0x00210C))
            (p.tertiary, p.onTertiary, p.tertiaryContainer, p.onTertiaryContainer) = (Color(hex: 0x7A5900), .white, Color(hex: 0xFFDF9E), Color(hex: 0x261A00))
            (p.background, p.onBackground, p.surface, p.onSurface) = (Color(hex: 0xFFF8F6), Color(hex: 0x231917), Color(hex: 0xFFF8F6), Color(hex: 0x231917))
            (p.surfaceVariant, p.onSurfaceVariant) = (Color(hex: 0xF5DDDA), Color(hex: 0x534340))
            (p.surfaceContainerLow, p.surfaceContainer, p.surfaceContainerHigh) = (Color(hex: 0xFFF0EE), Color(hex: 0xFCEAE7), Color(hex: 0xF6E4E1))
            (p.outline, p.outlineVariant) = (Color(hex: 0x857370), Color(hex: 0xD8C2BE))
        }
        return p
    }

    /// Same recipe as `GrafitApp`: palette seed (or Christmas), pure black, then CSS tokens.
    static func make(_ a: Appearance, systemDark: Bool) -> Palette {
        let dark = a.mode == "dark" || (a.mode == "system" && systemDark)
        var p: Palette
        if a.christmas { p = christmas(dark: dark) } else {
            p = baseline(dark: dark)
            let seed = seeds[min(max(a.color, 0), 6)]
            if dark {
                p.primary = seed.lerp(.white, 0.45); p.primaryContainer = seed.opacity(0.35)
                p.background = Color(hex: 0x111510); p.surface = Color(hex: 0x111510)
            } else {
                p.primary = seed; p.primaryContainer = seed.opacity(0.17)
                p.background = Color(hex: 0xF8FAF5); p.surface = Color(hex: 0xF8FAF5)
            }
        }
        if dark && a.pureBlack { p.background = .black; p.surface = .black }
        return p.applying(ThemeCss.tokens(a.customCss))
    }

    func applying(_ t: [String: String]) -> Palette {
        if t.isEmpty { return self }
        func c(_ n: String, _ f: Color) -> Color { t[n].flatMap { Color(css: $0) } ?? f }
        func on(_ n: String, _ bg: String, _ f: Color, _ actual: Color) -> Color { c(n, t[bg] != nil ? actual.contrast : f) }
        var p = self
        p.background = c("background", background); p.surface = c("surface", surface)
        p.primary = c("primary", primary); p.secondary = c("secondary", secondary); p.tertiary = c("tertiary", tertiary)
        p.primaryContainer = c("primary-container", t["primary"] != nil ? p.primary.lerp(p.background, 0.82) : primaryContainer)
        p.secondaryContainer = c("secondary-container", t["secondary"] != nil ? p.secondary.lerp(p.background, 0.82) : secondaryContainer)
        p.tertiaryContainer = c("tertiary-container", t["tertiary"] != nil ? p.tertiary.lerp(p.background, 0.82) : tertiaryContainer)
        p.onPrimary = on("on-primary", "primary", onPrimary, p.primary)
        p.onPrimaryContainer = c("on-primary-container", t["primary-container"] != nil || t["primary"] != nil ? p.primaryContainer.contrast : onPrimaryContainer)
        p.onSecondary = on("on-secondary", "secondary", onSecondary, p.secondary)
        p.onSecondaryContainer = c("on-secondary-container", t["secondary-container"] != nil || t["secondary"] != nil ? p.secondaryContainer.contrast : onSecondaryContainer)
        p.onTertiary = on("on-tertiary", "tertiary", onTertiary, p.tertiary)
        p.onTertiaryContainer = c("on-tertiary-container", t["tertiary-container"] != nil || t["tertiary"] != nil ? p.tertiaryContainer.contrast : onTertiaryContainer)
        p.onBackground = on("on-background", "background", onBackground, p.background)
        p.onSurface = on("on-surface", "surface", onSurface, p.surface)
        p.surfaceVariant = c("surface-variant", surfaceVariant)
        p.onSurfaceVariant = c("on-surface-variant", t["surface"] != nil ? p.surface.contrast.opacity(0.78) : onSurfaceVariant)
        p.surfaceContainerLow = c("card", t["surface"] != nil ? p.surface.lerp(p.primary, 0.04) : surfaceContainerLow)
        if t["surface"] != nil { p.surfaceContainer = p.surface; p.surfaceContainerHigh = p.surface.lerp(p.primary, 0.08) }
        p.outline = c("outline", outline); p.outlineVariant = c("outline-variant", outlineVariant)
        p.error = c("error", error); p.onError = on("on-error", "error", onError, p.error)
        p.errorContainer = c("error-container", errorContainer)
        p.onErrorContainer = on("on-error-container", "error-container", onErrorContainer, p.errorContainer)
        return p
    }
}

struct Theme {
    var palette: Palette
    var appearance: Appearance
    var tokens: [String: String]
    static let gradeDefaults: [UInt32] = [0xBA1A1A, 0xB65B16, 0x927000, 0x4D7C4A, 0x216B4A]

    func gradeAccent(_ n: Int?) -> Color? {
        guard let n, (1...5).contains(n) else { return nil }
        return tokens["grade-\(n)"].flatMap { Color(css: $0) } ?? Color(hex: Theme.gradeDefaults[n - 1])
    }
    func gradeContainer(_ n: Int?) -> Color { gradeAccent(n)?.lerp(palette.surface, 0.80) ?? palette.secondaryContainer }

    var radius: CGFloat { CGFloat(appearance.radius) }
    var large: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
    var medium: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
    var extraLarge: RoundedRectangle { RoundedRectangle(cornerRadius: radius + 8, style: .continuous) }
    var small: RoundedRectangle { RoundedRectangle(cornerRadius: 8, style: .continuous) }

    // Subject colours: twelve tones, stable per subject name.
    static let subjectPalette: [UInt32] = [0x3F6BD8, 0x0F8A7E, 0xC2477A, 0x8A5CD0, 0xD9822B, 0x2E8BC0, 0x6E8B1F, 0xB3502E, 0x5B6BA8, 0x9C6B3C, 0x1F9D55, 0xB0408F]
    static let subjectPaletteNames = ["Kék", "Türkiz", "Rózsa", "Lila", "Narancs", "Égkék", "Olajzöld", "Rozsda", "Indigó", "Barna", "Zöld", "Bíbor"]
    static func subjectKey(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    /// Same hash as Kotlin's `fold(7) { h, c -> h * 31 + c.code }` with 32-bit overflow, then floorMod.
    static func subjectColorIndex(_ subject: String, _ overrides: [String: Int]) -> Int {
        if let o = overrides[subjectKey(subject)], (0..<12).contains(o) { return o }
        var h: Int32 = 7
        for unit in subjectKey(subject).utf16 { h = h &* 31 &+ Int32(unit) }
        let m = Int(h) % 12
        return m < 0 ? m + 12 : m
    }
    func paletteColor(_ index: Int) -> Color {
        let base = Color(hex: Theme.subjectPalette[index])
        return palette.background.luminance < 0.4 ? base.lerp(.white, 0.35) : base
    }
    func subjectColor(_ subject: String) -> Color? {
        guard appearance.subjectColors, !subject.isBlank else { return nil }
        return paletteColor(Theme.subjectColorIndex(subject, appearance.subjectColorMap))
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme(palette: .baseline(dark: false), appearance: Appearance(), tokens: [:])
}
extension EnvironmentValues {
    var theme: Theme { get { self[ThemeKey.self] } set { self[ThemeKey.self] = newValue } }
}

// MARK: Typography (Material 3 type scale)

enum M3: CGFloat {
    case displaySmall = 36, headlineLarge = 32, headlineMedium = 28, headlineSmall = 24
    case titleLarge = 22, titleMedium = 16.01, titleSmall = 14.01
    case bodyLarge = 16, bodyMedium = 14, bodySmall = 12
    case labelLarge = 14.02, labelMedium = 12.01, labelSmall = 11
    var size: CGFloat { rawValue.rounded(.down) }
    var weight: Font.Weight {
        switch self {
        case .titleMedium, .titleSmall, .labelLarge, .labelMedium, .labelSmall: return .medium
        default: return .regular
        }
    }
}

private struct M3Font: ViewModifier {
    @Environment(\.theme) private var theme
    let style: M3
    let weight: Font.Weight?
    func body(content: Content) -> some View {
        let design: Font.Design = theme.appearance.fontFamily == "serif" ? .serif : theme.appearance.fontFamily == "mono" ? .monospaced : .default
        let size = UIFontMetrics.default.scaledValue(for: style.size * CGFloat(theme.appearance.textScale))
        return content.font(.system(size: size, weight: weight ?? style.weight, design: design))
    }
}
extension View {
    func m3(_ style: M3, _ weight: Font.Weight? = nil) -> some View { modifier(M3Font(style: style, weight: weight)) }
}

// MARK: Number formatting

enum Fmt {
    static func avg(_ v: Double?) -> String {
        guard let v else { return "—" }
        return String(format: "%.2f", v).replacingOccurrences(of: ".", with: ",")
    }
    static func avgRounded(_ v: Double?) -> String { avg(v.map(roundedGradeAverage)) }
    static func signed(_ v: Double) -> String { (v >= 0 ? "+" : "") + avg(v) }
    static func ft(_ v: Int) -> String {
        let f = NumberFormatter(); f.numberStyle = .decimal; f.locale = SchoolTime.locale
        return (f.string(from: NSNumber(value: v)) ?? "\(v)") + " Ft"
    }
    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func pretty(_ iso: String) -> String { Day(string: iso).map { $0.format("MMM d., EEEE") } ?? iso }
    static func relative(_ iso: String) -> String? {
        guard let d = Day(string: iso) else { return nil }
        let days = Day.today.days(until: d)
        switch days { case 0: return "Mára"; case 1: return "Holnapra"; case 2...6: return "\(days) nap múlva"; case ..<0: return "Lejárt"; default: return nil }
    }
}

// MARK: Haptics

enum Haptics {
    static func tab() { UISelectionFeedbackGenerator().selectionChanged() }
    static func long() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
}
