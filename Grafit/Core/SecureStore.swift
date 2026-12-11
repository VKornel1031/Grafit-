import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif
#if canImport(Security)
import Security
#endif

/// Small string key-value storage, the iOS counterpart of Android's encrypted preferences.
protocol StringStore: AnyObject {
    func read(_ name: String) -> String?
    func write(_ name: String, _ value: String) throws
    func clear() throws
}

#if canImport(CryptoKit) && canImport(Security)
/// Values are AES-GCM encrypted with a device-only Keychain key and kept in Application Support
/// with iOS data protection. Nothing is included in iCloud or iTunes backups.
final class SecureStore: StringStore, @unchecked Sendable {
    private let directory: URL
    private let lock = NSLock()
    private static let keyLock = NSLock()

    init(_ name: String = "grafit_private") {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("Grafit", isDirectory: true).appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        var dir = directory
        try? dir.setResourceValues(values)
    }

    private func file(_ name: String) -> URL {
        let safe = Data(SHA256.hash(data: Data(name.utf8))).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(safe)
    }

    private static func key() throws -> SymmetricKey {
        keyLock.lock(); defer { keyLock.unlock() }
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "hu.grafit.storage",
                                    kSecAttrAccount as String: "grafit_storage",
                                    kSecReturnData as String: true]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data {
            return SymmetricKey(data: data)
        }
        let key = SymmetricKey(size: .bits256)
        let data = key.withUnsafeBytes { Data($0) }
        let add: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                  kSecAttrService as String: "hu.grafit.storage",
                                  kSecAttrAccount as String: "grafit_storage",
                                  kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                                  kSecValueData as String: data]
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else { throw InvalidData("A biztonságos kulcs nem hozható létre (\(status)).") }
        return key
    }

    func read(_ name: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        let url = file(name)
        guard let stored = try? Data(contentsOf: url) else { return nil }
        do {
            let box = try AES.GCM.SealedBox(combined: stored)
            return String(decoding: try AES.GCM.open(box, using: Self.key()), as: UTF8.self)
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    func write(_ name: String, _ value: String) throws {
        lock.lock(); defer { lock.unlock() }
        guard let sealed = try AES.GCM.seal(Data(value.utf8), using: Self.key()).combined else {
            throw InvalidData("A biztonságos mentés sikertelen.")
        }
        try sealed.write(to: file(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func clear() throws {
        lock.lock(); defer { lock.unlock() }
        for url in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
            try FileManager.default.removeItem(at: url)
        }
    }
}
#else
/// Used only to type-check the core on non-Apple platforms.
final class SecureStore: StringStore, @unchecked Sendable {
    private var values: [String: String] = [:]
    private let lock = NSLock()
    init(_ name: String = "grafit_private") {}
    func read(_ name: String) -> String? { lock.lock(); defer { lock.unlock() }; return values[name] }
    func write(_ name: String, _ value: String) throws { lock.lock(); defer { lock.unlock() }; values[name] = value }
    func clear() throws { lock.lock(); defer { lock.unlock() }; values = [:] }
}
#endif

/// Hex SHA-256 used to name per-account records.
func accountHash(_ account: String) -> String {
    #if canImport(CryptoKit)
    return Data(SHA256.hash(data: Data(account.utf8))).map { String(format: "%02x", $0) }.joined()
    #else
    return String(account.utf8.reduce(UInt64(1469598103934665603)) { ($0 ^ UInt64($1)) &* 1099511628211 }, radix: 16)
    #endif
}
