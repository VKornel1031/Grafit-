import Foundation

/// Raw KRÉTA rows are kept as JSON dictionaries, just like the Android cache does.
typealias JSON = [String: Any]

extension Dictionary where Key == String, Value == Any {
    /// Same semantics as the Android `JSONObject.text`: missing or null gives the fallback.
    func text(_ key: String, _ fallback: String = "") -> String {
        guard let value = self[key], !(value is NSNull) else { return fallback }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return "\(value)"
    }
    func isNull(_ key: String) -> Bool { self[key] == nil || self[key] is NSNull }
    func int(_ key: String, _ fallback: Int = 0) -> Int {
        guard let value = self[key], !(value is NSNull) else { return fallback }
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) ?? Int(Double(string) ?? Double(fallback)) }
        return fallback
    }
    func int64(_ key: String, _ fallback: Int64 = 0) -> Int64 {
        guard let value = self[key], !(value is NSNull) else { return fallback }
        if let number = value as? NSNumber { return number.int64Value }
        if let string = value as? String { return Int64(string) ?? fallback }
        return fallback
    }
    func double(_ key: String, _ fallback: Double) -> Double {
        guard let value = self[key], !(value is NSNull) else { return fallback }
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) ?? fallback }
        return fallback
    }
    func bool(_ key: String, _ fallback: Bool = false) -> Bool {
        guard let value = self[key], !(value is NSNull) else { return fallback }
        if let number = value as? NSNumber { return number.boolValue }
        if let string = value as? String { return string.lowercased() == "true" }
        return fallback
    }
    func object(_ key: String) -> JSON? { self[key] as? JSON }
    func objects(_ key: String) -> [JSON] { (self[key] as? [Any])?.compactMap { $0 as? JSON } ?? [] }
    func has(_ key: String) -> Bool { self[key] != nil }
    /// `Tantargy.Nev`, falling back to the row's own `Nev`, then "Egyéb".
    func subject() -> String { object("Tantargy")?.text("Nev") ?? text("Nev", "Egyéb") }
}

enum JSONText {
    static func parseObject(_ string: String) -> JSON? {
        guard let data = string.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? JSON
    }
    static func parseAny(_ string: String) throws -> Any {
        try JSONSerialization.jsonObject(with: Data(string.utf8), options: [.fragmentsAllowed])
    }
    static func string(_ value: Any) -> String {
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}

struct InvalidData: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension Array {
    /// Order-preserving de-duplication by a key.
    func distinct<K: Hashable>(by key: (Element) -> K) -> [Element] {
        var seen = Set<K>()
        return filter { seen.insert(key($0)).inserted }
    }
}
extension Array where Element: Hashable {
    func distinct() -> [Element] { distinct { $0 } }
}
