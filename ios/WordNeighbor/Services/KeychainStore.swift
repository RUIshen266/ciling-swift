import Foundation
import Security
import LocalAuthentication

/// Token 只进 Keychain，绝不写 UserDefaults / 日志 / 崩溃上报。
/// APP_DESIGN_PLAN.md §5、§8
enum KeychainStore {
    private static let service = "icu.ciling.wordneighbor"

    static func set(_ value: String, key: String) throws {
        guard let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            // 仅本机、仅解锁态可读；不随 iCloud 钥匙串同步
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemAdd((query.merging(attrs) { _, new in new }) as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        } else if status != errSecSuccess {
            throw KeychainError.writeFailed(status)
        }
    }

    static func string(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func remove(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }

    enum Key {
        static let token = "auth.token"
        static let lastEmail = "auth.lastEmail"
        static let lastPosition = "deck.lastPosition"
    }
}

enum KeychainError: LocalizedError {
    case writeFailed(OSStatus)
    var errorDescription: String? { "钥匙串写入失败（\(String(describing: self))）" }
}

/// P2 生物识别：解锁门禁在 App 启动层，Token 本体仍在 Keychain。
/// 优点是不会因为后台刷新/静默请求被反复要求刷脸。
enum BiometricLock {
    static var isAvailable: Bool {
        var error: NSError?
        let ok = LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        return ok
    }

    @discardableResult
    static func authenticate(reason: String = "解锁词邻") async throws -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = "使用密码"
        return try await withCheckedThrowingContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, error in
                if ok { continuation.resume(returning: true) }
                else if let laError = error as? LAError, laError.code == .userCancel {
                    continuation.resume(returning: false)
                } else if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: false) }
            }
        }
    }
}
