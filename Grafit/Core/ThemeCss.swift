import Foundation

/// A deliberately bounded CSS custom-property dialect translated into native theme tokens.
enum ThemeCss {
    static let colors: [String] = ["primary", "on-primary", "primary-container", "on-primary-container",
        "secondary", "on-secondary", "secondary-container", "on-secondary-container",
        "tertiary", "on-tertiary", "tertiary-container", "on-tertiary-container", "background", "on-background",
        "surface", "on-surface", "surface-variant", "on-surface-variant", "card", "outline", "outline-variant",
        "error", "on-error", "error-container", "on-error-container"] + (1...5).map { "grade-\($0)" }
    static let enums: [String: [String]] = ["toolbar": ["pill", "standard"], "navigation": ["pill", "standard"],
        "card-style": ["filled", "outlined", "elevated"], "font-family": ["sans", "serif", "mono"]]
    static let template = ":root {\n  --grafit-primary: #506A53;\n  --grafit-grade-5: #216B4A;\n  --grafit-radius: 24px;\n  --grafit-toolbar: pill;\n}\n"

    /// Ordered tokens (the order is kept when formatting again).
    static func parse(_ css: String) throws -> [(String, String)] {
        guard css.count <= 16_384 else { throw InvalidData("A téma legfeljebb 16 384 karakter lehet.") }
        let clean = css.replacingOccurrences(of: "/\\*[\\s\\S]*?\\*/", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return [] }
        guard let opening = clean.firstIndex(of: "{"),
              clean[..<opening].trimmingCharacters(in: .whitespacesAndNewlines) == ":root", clean.hasSuffix("}") else {
            throw InvalidData("A téma egy :root { … } blokk legyen. Csak Grafit CSS-változók használhatók.")
        }
        let body = clean[clean.index(after: opening)..<clean.index(before: clean.endIndex)]
        guard !body.contains("{") && !body.contains("}") else { throw InvalidData("Csak egyetlen :root blokk használható.") }
        var result: [(String, String)] = []
        for declaration in body.split(separator: ";") where !String(declaration).isBlank {
            let d = declaration.trimmingCharacters(in: .whitespacesAndNewlines)
            let pair = d.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard pair.count == 2, pair[0].hasPrefix("--grafit-") else { throw InvalidData("Hibás CSS-változó: \(d.prefix(70))") }
            let name = String(pair[0].dropFirst("--grafit-".count)), value = pair[1]
            if colors.contains(name) {
                guard value.range(of: "^#[0-9a-fA-F]{3}([0-9a-fA-F]{3})?$", options: .regularExpression) != nil else {
                    throw InvalidData("\(name): #RGB vagy #RRGGBB szín szükséges.")
                }
            } else if let allowed = enums[name] {
                guard allowed.contains(value) else { throw InvalidData("\(name): \(allowed.joined(separator: ", ")) használható.") }
            } else if name == "radius" {
                guard value.range(of: "^[0-9]+(\\.[0-9]+)?px$", options: .regularExpression) != nil,
                      let v = Double(value.dropLast(2)), (0...40).contains(v) else { throw InvalidData("radius: 0px–40px használható.") }
            } else if name == "font-scale" {
                guard let v = Double(value), (0.85...1.3).contains(v) else { throw InvalidData("font-scale: 0.85–1.30 használható.") }
            } else {
                throw InvalidData("Ismeretlen Grafit-változó: \(name)")
            }
            result.removeAll { $0.0 == name }
            result.append((name, value))
        }
        return result
    }
    static func tokens(_ css: String) -> [String: String] {
        Dictionary((try? parse(css)) ?? [], uniquingKeysWith: { _, b in b })
    }
    static func format(_ tokens: [(String, String)]) -> String {
        tokens.isEmpty ? "" : ":root {\n" + tokens.map { "  --grafit-\($0.0): \($0.1);" }.joined(separator: "\n") + "\n}"
    }
    static func resetColors(_ css: String) throws -> String { format(try parse(css).filter { !colors.contains($0.0) }) }
    static func replace(_ css: String, _ name: String, _ value: String?) throws -> String {
        var t = try parse(css)
        if let value {
            if let i = t.firstIndex(where: { $0.0 == name }) { t[i].1 = value } else { t.append((name, value)) }
        } else { t.removeAll { $0.0 == name } }
        let out = format(t); _ = try parse(out); return out
    }
}
