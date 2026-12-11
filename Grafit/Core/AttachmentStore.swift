import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

struct ToolAttachment: Hashable { let id: String; let name: String; let mime: String }

/// Encrypted per-account copies of excuse documents and floor plans (max. 8 MB each).
final class AttachmentStore: @unchecked Sendable {
    static let maxBytes = 8 * 1024 * 1024
    private let root: URL
    private let lock = NSLock()

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Grafit/school_attachments", isDirectory: true)
    }

    private func file(_ account: String, _ id: String) throws -> URL {
        guard id.range(of: "^[0-9a-fA-F-]{36}$", options: .regularExpression) != nil else { throw InvalidData("Érvénytelen melléklet.") }
        let dir = root.appendingPathComponent(accountHash(account), isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(id.lowercased() + ".bin")
    }

    static func mime(for name: String, data: Data) -> String {
        if data.prefix(5) == Data("%PDF-".utf8) { return "application/pdf" }
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
        if data.starts(with: [0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
        if data.starts(with: Array("GIF8".utf8)) { return "image/gif" }
        if data.count > 12 && data[8..<12] == Data("WEBP".utf8) { return "image/webp" }
        if data.count > 12 && (data[4..<12] == Data("ftypheic".utf8) || data[4..<12] == Data("ftypheix".utf8) || data[4..<12] == Data("ftypmif1".utf8)) { return "image/heic" }
        return ""
    }

    func importData(_ data: Data, name: String, account: String) throws -> ToolAttachment {
        guard !data.isEmpty else { throw InvalidData("A fájl üres.") }
        guard data.count <= Self.maxBytes else { throw InvalidData("Egy melléklet legfeljebb 8 MB lehet.") }
        let mime = Self.mime(for: name, data: data)
        guard !mime.isEmpty else { throw InvalidData("Válassz PDF-et vagy támogatott képet.") }
        let id = UUID().uuidString.lowercased()
        #if canImport(CryptoKit)
        guard let sealed = try AES.GCM.seal(data, using: try Self.key()).combined else { throw InvalidData("A melléklet mentése sikertelen.") }
        lock.lock(); defer { lock.unlock() }
        try sealed.write(to: try file(account, id), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #endif
        let clean = String((name as NSString).lastPathComponent.prefix(100))
        return ToolAttachment(id: id, name: clean.isBlank ? "Dokumentum" : clean, mime: mime)
    }

    func bytes(_ account: String, _ id: String) throws -> Data {
        lock.lock(); defer { lock.unlock() }
        let raw = try Data(contentsOf: try file(account, id))
        #if canImport(CryptoKit)
        return try AES.GCM.open(try AES.GCM.SealedBox(combined: raw), using: try Self.key())
        #else
        return raw
        #endif
    }

    func remove(_ account: String, _ id: String) {
        guard !id.isBlank, let url = try? file(account, id) else { return }
        lock.lock(); defer { lock.unlock() }
        try? FileManager.default.removeItem(at: url)
    }

    /// A temporary plain copy for Quick Look / sharing, cleaned up after an hour.
    func export(_ account: String, _ id: String, mime: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("school_exports", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            if let d = try? old.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, Date().timeIntervalSince(d) > 3600 {
                try? FileManager.default.removeItem(at: old)
            }
        }
        let ext = mime == "application/pdf" ? "pdf" : mime == "image/png" ? "png" : mime == "image/webp" ? "webp" : mime == "image/gif" ? "gif" : mime.hasPrefix("image/hei") ? "heic" : "jpg"
        let url = folder.appendingPathComponent("\(UUID().uuidString).\(ext)")
        try bytes(account, id).write(to: url, options: .atomic)
        return url
    }

    #if canImport(CryptoKit)
    private static let keyLock = NSLock()
    private static func key() throws -> SymmetricKey {
        keyLock.lock(); defer { keyLock.unlock() }
        let store = SecureStore("grafit_attachment_key")
        if let existing = store.read("key"), let data = Data(base64Encoded: existing) { return SymmetricKey(data: data) }
        let key = SymmetricKey(size: .bits256)
        try store.write("key", key.withUnsafeBytes { Data($0) }.base64EncodedString())
        return key
    }
    #endif
}
