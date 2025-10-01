//
//  KeychainManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  安全的 Keychain 存取管理，用於儲存敏感資料

import Foundation
import Security

// MARK: - Keychain Error
enum KeychainError: LocalizedError {
    case itemNotFound
    case duplicateItem
    case invalidData
    case unhandledError(status: OSStatus)

    var errorDescription: String? {
        switch self {
        case .itemNotFound:
            return "項目未找到"
        case .duplicateItem:
            return "項目已存在"
        case .invalidData:
            return "無效的資料格式"
        case .unhandledError(let status):
            return "Keychain 錯誤: \(status)"
        }
    }
}

// MARK: - Keychain Manager
final class KeychainManager {
    static let shared = KeychainManager()

    private init() {}

    // MARK: - Keys
    enum KeychainKey: String, CaseIterable {
        case deviceId = "com.rescuemap.deviceId"
        case deviceToken = "com.rescuemap.deviceToken"
        case pushToken = "com.rescuemap.pushToken"
        case userCredentials = "com.rescuemap.userCredentials"
        case encryptionKey = "com.rescuemap.encryptionKey"
        case registrationStatus = "com.rescuemap.registrationStatus"
    }

    // MARK: - Generic Save/Load

    /// 儲存資料到 Keychain
    func save<T: Codable>(_ item: T, for key: KeychainKey, accessible: CFString = kSecAttrAccessibleAfterFirstUnlock) throws {
        let encoder = JSONEncoder()
        let data = try encoder.encode(item)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecAttrAccessible as String: accessible,
            kSecValueData as String: data
        ]

        // 先嘗試刪除舊的項目
        SecItemDelete(query as CFDictionary)

        // 添加新項目
        let status = SecItemAdd(query as CFDictionary, nil)

        guard status == errSecSuccess else {
            throw KeychainError.unhandledError(status: status)
        }
    }

    /// 從 Keychain 載入資料
    func load<T: Codable>(_ type: T.Type, for key: KeychainKey) throws -> T {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)

        guard status == errSecSuccess else {
            if status == errSecItemNotFound {
                throw KeychainError.itemNotFound
            }
            throw KeychainError.unhandledError(status: status)
        }

        guard let data = dataTypeRef as? Data else {
            throw KeychainError.invalidData
        }

        let decoder = JSONDecoder()
        return try decoder.decode(type, from: data)
    }

    /// 刪除 Keychain 項目
    func delete(for key: KeychainKey) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue
        ]

        let status = SecItemDelete(query as CFDictionary)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unhandledError(status: status)
        }
    }

    /// 檢查項目是否存在
    func exists(for key: KeychainKey) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: false,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    /// 清除所有 Keychain 項目
    func clearAll() {
        for key in KeychainKey.allCases {
            try? delete(for: key)
        }
    }

    // MARK: - Specific Methods

    /// 儲存 Device ID
    func saveDeviceId(_ deviceId: String) throws {
        try save(deviceId, for: .deviceId)
    }

    /// 載入 Device ID
    func loadDeviceId() -> String? {
        try? load(String.self, for: .deviceId)
    }

    /// 儲存裝置註冊狀態
    func saveRegistrationStatus(_ status: DeviceRegistrationStatus) throws {
        try save(status, for: .registrationStatus)
    }

    /// 載入裝置註冊狀態
    func loadRegistrationStatus() -> DeviceRegistrationStatus? {
        try? load(DeviceRegistrationStatus.self, for: .registrationStatus)
    }

    /// 儲存推播 Token
    func savePushToken(_ token: String) throws {
        try save(token, for: .pushToken)
    }

    /// 載入推播 Token
    func loadPushToken() -> String? {
        try? load(String.self, for: .pushToken)
    }

    // MARK: - Encryption Key Management

    /// 產生或取得加密金鑰
    func getOrCreateEncryptionKey() throws -> Data {
        if let existingKey = try? load(Data.self, for: .encryptionKey) {
            return existingKey
        }

        // 產生新的 256-bit 金鑰
        var keyData = Data(count: 32)
        let result = keyData.withUnsafeMutableBytes { bytes in
            SecRandomCopyBytes(kSecRandomDefault, 32, bytes.bindMemory(to: UInt8.self).baseAddress!)
        }

        guard result == errSecSuccess else {
            throw KeychainError.unhandledError(status: result)
        }

        try save(keyData, for: .encryptionKey, accessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly)
        return keyData
    }
}

// MARK: - Device Registration Status
struct DeviceRegistrationStatus: Codable {
    let deviceId: String
    let registeredAt: Date
    let appVersion: String
    let lastSyncDate: Date?
}

// MARK: - Secure User Defaults Extension
extension UserDefaults {
    /// 從 UserDefaults 遷移到 Keychain
    func migrateToKeychain() {
        let keychainManager = KeychainManager.shared

        // 遷移 Device ID
        if let deviceId = self.string(forKey: "DEVICE_ID"),
           keychainManager.loadDeviceId() == nil {
            try? keychainManager.saveDeviceId(deviceId)
            self.removeObject(forKey: "DEVICE_ID")
            debugPrint("✅ 已遷移 Device ID 到 Keychain")
        }

        // 遷移其他敏感資料...
    }
}