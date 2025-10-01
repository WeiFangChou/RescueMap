//
//  SecureDataStore.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  加密的資料儲存服務，用於保護快取和敏感資料

import Foundation
import CryptoKit
import CommonCrypto

// MARK: - Secure Data Store
final class SecureDataStore {
    static let shared = SecureDataStore()

    private let keychainManager = KeychainManager.shared
    private let fileManager = FileManager.default
    private let encryptedDirectory: URL

    private var encryptionKey: SymmetricKey?

    private init() {
        // 設定加密資料目錄
        let documentsDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        encryptedDirectory = documentsDirectory.appendingPathComponent("EncryptedData", isDirectory: true)

        // 創建目錄
        try? fileManager.createDirectory(at: encryptedDirectory, withIntermediateDirectories: true)

        // 載入或創建加密金鑰
        loadOrCreateEncryptionKey()
    }

    // MARK: - Key Management

    private func loadOrCreateEncryptionKey() {
        do {
            let keyData = try keychainManager.getOrCreateEncryptionKey()
            encryptionKey = SymmetricKey(data: keyData)
        } catch {
            debugPrint("❌ 無法載入或創建加密金鑰: \(error)")
            // 使用臨時金鑰（不建議用於生產）
            encryptionKey = SymmetricKey(size: .bits256)
        }
    }

    // MARK: - Encryption/Decryption

    /// 加密資料
    func encrypt<T: Codable>(_ object: T) throws -> Data {
        guard let key = encryptionKey else {
            throw SecurityError.noEncryptionKey
        }

        let encoder = JSONEncoder()
        let data = try encoder.encode(object)

        // 使用 AES-GCM 加密
        let sealedBox = try AES.GCM.seal(data, using: key)

        guard let combined = sealedBox.combined else {
            throw SecurityError.encryptionFailed
        }

        return combined
    }

    /// 解密資料
    func decrypt<T: Codable>(_ encryptedData: Data, type: T.Type) throws -> T {
        guard let key = encryptionKey else {
            throw SecurityError.noEncryptionKey
        }

        // 解密
        let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
        let decryptedData = try AES.GCM.open(sealedBox, using: key)

        // 解碼
        let decoder = JSONDecoder()
        return try decoder.decode(type, from: decryptedData)
    }

    // MARK: - Secure Storage Operations

    /// 安全儲存物件
    func secureStore<T: Codable>(_ object: T, for key: String) throws {
        let encryptedData = try encrypt(object)
        let fileURL = encryptedFileURL(for: key)

        try encryptedData.write(to: fileURL)
        debugPrint("🔐 安全儲存資料: \(key)")
    }

    /// 安全載入物件
    func secureLoad<T: Codable>(_ type: T.Type, for key: String) throws -> T {
        let fileURL = encryptedFileURL(for: key)

        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw SecurityError.dataNotFound
        }

        let encryptedData = try Data(contentsOf: fileURL)
        return try decrypt(encryptedData, type: type)
    }

    /// 刪除安全儲存的資料
    func secureDelete(for key: String) throws {
        let fileURL = encryptedFileURL(for: key)

        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
            debugPrint("🗑️ 刪除安全資料: \(key)")
        }
    }

    /// 檢查資料是否存在
    func exists(for key: String) -> Bool {
        let fileURL = encryptedFileURL(for: key)
        return fileManager.fileExists(atPath: fileURL.path)
    }

    // MARK: - Batch Operations

    /// 安全儲存多個物件
    func secureBatchStore<T: Codable>(_ objects: [String: T]) throws {
        for (key, object) in objects {
            try secureStore(object, for: key)
        }
    }

    /// 清除所有加密資料
    func clearAll() throws {
        try fileManager.removeItem(at: encryptedDirectory)
        try fileManager.createDirectory(at: encryptedDirectory, withIntermediateDirectories: true)
        debugPrint("🗑️ 清除所有加密資料")
    }

    // MARK: - Helper Methods

    private func encryptedFileURL(for key: String) -> URL {
        let safeKey = key.replacingOccurrences(of: "/", with: "_")
        let hashedKey = SHA256.hash(data: Data(safeKey.utf8))
        let filename = hashedKey.compactMap { String(format: "%02x", $0) }.joined().prefix(16) + ".encrypted"
        return encryptedDirectory.appendingPathComponent(String(filename))
    }

    // MARK: - Size Management

    /// 取得加密資料目錄大小
    func getStorageSize() -> Int64 {
        guard let files = try? fileManager.contentsOfDirectory(at: encryptedDirectory,
                                                               includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }

        return files.reduce(0) { total, fileURL in
            let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return total + Int64(size)
        }
    }

    /// 清理過期的加密資料
    func cleanupExpiredData(olderThan days: Int = 30) throws {
        let cutoffDate = Date().addingTimeInterval(-Double(days * 24 * 60 * 60))

        guard let files = try? fileManager.contentsOfDirectory(at: encryptedDirectory,
                                                               includingPropertiesForKeys: [.contentModificationDateKey]) else { return }

        for fileURL in files {
            if let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
               let modificationDate = attributes[.modificationDate] as? Date,
               modificationDate < cutoffDate {
                try fileManager.removeItem(at: fileURL)
                debugPrint("🗑️ 清理過期資料: \(fileURL.lastPathComponent)")
            }
        }
    }
}

// MARK: - Security Error
enum SecurityError: LocalizedError {
    case noEncryptionKey
    case encryptionFailed
    case decryptionFailed
    case dataNotFound
    case invalidData

    var errorDescription: String? {
        switch self {
        case .noEncryptionKey:
            return "加密金鑰不存在"
        case .encryptionFailed:
            return "資料加密失敗"
        case .decryptionFailed:
            return "資料解密失敗"
        case .dataNotFound:
            return "找不到加密資料"
        case .invalidData:
            return "無效的資料格式"
        }
    }
}

// MARK: - Secure Cache Manager
final class SecureCacheManager {
    static let shared = SecureCacheManager()

    private let secureStore = SecureDataStore.shared

    private init() {}

    /// 快取救災要求
    func cacheDisasterRequests(_ requests: [DisasterRequest]) {
        try? secureStore.secureStore(requests, for: "disaster_requests_cache")
    }

    /// 載入快取的救災要求
    func loadCachedDisasterRequests() -> [DisasterRequest]? {
        try? secureStore.secureLoad([DisasterRequest].self, for: "disaster_requests_cache")
    }

    /// 快取志工資料
    func cacheVolunteers(_ volunteers: [Volunteer]) {
        try? secureStore.secureStore(volunteers, for: "volunteers_cache")
    }

    /// 載入快取的志工資料
    func loadCachedVolunteers() -> [Volunteer]? {
        try? secureStore.secureLoad([Volunteer].self, for: "volunteers_cache")
    }

    /// 清除所有快取
    func clearAllCache() {
        try? secureStore.clearAll()
    }
}