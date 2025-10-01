//
//  CacheService.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  優化的快取服務，支援多層級快取、過期管理和智能清理

import Foundation
import Combine

// MARK: - Cache Policy
enum CachePolicy {
    case memory
    case disk
    case hybrid // Memory + Disk
    case none
}

// MARK: - Cache Entry
struct CacheEntry<T: Codable>: Codable {
    let data: T
    let timestamp: Date
    let expirationTime: TimeInterval

    var isExpired: Bool {
        return Date().timeIntervalSince(timestamp) > expirationTime
    }
}

// MARK: - Cache Protocol
protocol CacheProtocol {
    func save<T: Codable>(_ object: T, for key: String, expiration: TimeInterval)
    func load<T: Codable>(_ type: T.Type, for key: String) -> T?
    func remove(for key: String)
    func removeExpired()
    func clearAll()
    func exists(for key: String) -> Bool
    func age(for key: String) -> TimeInterval?
}

// MARK: - Memory Cache
final class MemoryCache: CacheProtocol {
    private let cache = NSCache<NSString, NSData>()
    private var metadata: [String: Date] = [:]
    private let metadataQueue = DispatchQueue(label: "com.rescuemap.memorycache", attributes: .concurrent)

    init(costLimit: Int = 50_000_000, countLimit: Int = 1000) { // 50MB, 1000 items
        cache.totalCostLimit = costLimit
        cache.countLimit = countLimit
    }

    func save<T: Codable>(_ object: T, for key: String, expiration: TimeInterval = 300) {
        let entry = CacheEntry(data: object, timestamp: Date(), expirationTime: expiration)

        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(entry)
            cache.setObject(data as NSData, forKey: key as NSString, cost: data.count)

            metadataQueue.async(flags: .barrier) {
                self.metadata[key] = Date()
            }
        } catch {
            debugPrint("❌ Memory cache save failed: \(error)")
        }
    }

    func load<T: Codable>(_ type: T.Type, for key: String) -> T? {
        guard let data = cache.object(forKey: key as NSString) as Data? else { return nil }

        do {
            let decoder = JSONDecoder()
            let entry = try decoder.decode(CacheEntry<T>.self, from: data)

            if entry.isExpired {
                remove(for: key)
                return nil
            }

            return entry.data
        } catch {
            debugPrint("❌ Memory cache load failed: \(error)")
            return nil
        }
    }

    func remove(for key: String) {
        cache.removeObject(forKey: key as NSString)
        metadataQueue.async(flags: .barrier) {
            self.metadata.removeValue(forKey: key)
        }
    }

    func removeExpired() {
        metadataQueue.sync {
            for key in metadata.keys {
                if load(Data.self, for: key) == nil {
                    remove(for: key)
                }
            }
        }
    }

    func clearAll() {
        cache.removeAllObjects()
        metadataQueue.async(flags: .barrier) {
            self.metadata.removeAll()
        }
    }

    func exists(for key: String) -> Bool {
        return cache.object(forKey: key as NSString) != nil
    }

    func age(for key: String) -> TimeInterval? {
        return metadataQueue.sync {
            guard let timestamp = metadata[key] else { return nil }
            return Date().timeIntervalSince(timestamp)
        }
    }
}

// MARK: - Disk Cache
final class DiskCache: CacheProtocol {
    private let fileManager = FileManager.default
    private let cacheDirectory: URL
    private let ioQueue = DispatchQueue(label: "com.rescuemap.diskcache", qos: .utility)

    init(name: String = "RescueMapCache") {
        let paths = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        cacheDirectory = paths[0].appendingPathComponent(name)

        // Create cache directory if needed
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func save<T: Codable>(_ object: T, for key: String, expiration: TimeInterval = 3600) {
        let entry = CacheEntry(data: object, timestamp: Date(), expirationTime: expiration)
        let url = fileURL(for: key)

        ioQueue.async {
            do {
                let encoder = JSONEncoder()
                let data = try encoder.encode(entry)
                try data.write(to: url)
            } catch {
                debugPrint("❌ Disk cache save failed: \(error)")
            }
        }
    }

    func load<T: Codable>(_ type: T.Type, for key: String) -> T? {
        let url = fileURL(for: key)

        guard fileManager.fileExists(atPath: url.path) else { return nil }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let entry = try decoder.decode(CacheEntry<T>.self, from: data)

            if entry.isExpired {
                remove(for: key)
                return nil
            }

            return entry.data
        } catch {
            debugPrint("❌ Disk cache load failed: \(error)")
            return nil
        }
    }

    func remove(for key: String) {
        let url = fileURL(for: key)
        ioQueue.async {
            try? self.fileManager.removeItem(at: url)
        }
    }

    func removeExpired() {
        ioQueue.async {
            guard let files = try? self.fileManager.contentsOfDirectory(at: self.cacheDirectory,
                                                                       includingPropertiesForKeys: nil) else { return }

            for fileURL in files {
                if let data = try? Data(contentsOf: fileURL),
                   let entry = try? JSONDecoder().decode(CacheEntry<Data>.self, from: data),
                   entry.isExpired {
                    try? self.fileManager.removeItem(at: fileURL)
                }
            }
        }
    }

    func clearAll() {
        ioQueue.async {
            try? self.fileManager.removeItem(at: self.cacheDirectory)
            try? self.fileManager.createDirectory(at: self.cacheDirectory, withIntermediateDirectories: true)
        }
    }

    func exists(for key: String) -> Bool {
        let url = fileURL(for: key)
        return fileManager.fileExists(atPath: url.path)
    }

    func age(for key: String) -> TimeInterval? {
        let url = fileURL(for: key)
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let modificationDate = attributes[.modificationDate] as? Date else { return nil }
        return Date().timeIntervalSince(modificationDate)
    }

    private func fileURL(for key: String) -> URL {
        let safeKey = key.replacingOccurrences(of: "/", with: "_")
        return cacheDirectory.appendingPathComponent("\(safeKey).cache")
    }

    func cacheSize() -> Int64 {
        guard let files = try? fileManager.contentsOfDirectory(at: cacheDirectory,
                                                               includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }

        return files.reduce(0) { total, fileURL in
            let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return total + Int64(size)
        }
    }
}

// MARK: - Hybrid Cache (Memory + Disk)
final class HybridCache: CacheProtocol {
    private let memoryCache: MemoryCache
    private let diskCache: DiskCache

    init(memoryCache: MemoryCache = MemoryCache(), diskCache: DiskCache = DiskCache()) {
        self.memoryCache = memoryCache
        self.diskCache = diskCache
    }

    func save<T: Codable>(_ object: T, for key: String, expiration: TimeInterval = 900) {
        // Save to both memory and disk
        memoryCache.save(object, for: key, expiration: expiration)
        diskCache.save(object, for: key, expiration: expiration * 2) // Disk cache lasts longer
    }

    func load<T: Codable>(_ type: T.Type, for key: String) -> T? {
        // Try memory first
        if let cached = memoryCache.load(type, for: key) {
            return cached
        }

        // Fall back to disk
        if let cached = diskCache.load(type, for: key) {
            // Promote to memory cache
            memoryCache.save(cached, for: key, expiration: 300)
            return cached
        }

        return nil
    }

    func remove(for key: String) {
        memoryCache.remove(for: key)
        diskCache.remove(for: key)
    }

    func removeExpired() {
        memoryCache.removeExpired()
        diskCache.removeExpired()
    }

    func clearAll() {
        memoryCache.clearAll()
        diskCache.clearAll()
    }

    func exists(for key: String) -> Bool {
        return memoryCache.exists(for: key) || diskCache.exists(for: key)
    }

    func age(for key: String) -> TimeInterval? {
        return memoryCache.age(for: key) ?? diskCache.age(for: key)
    }
}

// MARK: - Cache Service
final class CacheService: CacheServiceProtocol, ServiceProtocol {
    static let shared = CacheService()

    private let cache: CacheProtocol
    private var cleanupTimer: Timer?

    init(policy: CachePolicy = .hybrid) {
        switch policy {
        case .memory:
            cache = MemoryCache()
        case .disk:
            cache = DiskCache()
        case .hybrid:
            cache = HybridCache()
        case .none:
            cache = NullCache() // No-op cache for testing
        }
    }

    func setup() {
        // Schedule periodic cleanup
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in
            self.cache.removeExpired()
        }
    }

    func tearDown() {
        cleanupTimer?.invalidate()
        cleanupTimer = nil
    }

    // MARK: - CacheServiceProtocol

    func save<T: Codable>(_ object: T, for key: String) {
        cache.save(object, for: key, expiration: 900) // Default 15 minutes
    }

    func load<T: Codable>(_ type: T.Type, for key: String) -> T? {
        return cache.load(type, for: key)
    }

    func remove(for key: String) {
        cache.remove(for: key)
    }

    func clearAll() {
        cache.clearAll()
    }

    // MARK: - Additional Methods

    func saveWithExpiration<T: Codable>(_ object: T, for key: String, expiration: TimeInterval) {
        cache.save(object, for: key, expiration: expiration)
    }

    func preload<T: Codable>(_ objects: [T], withKeys keys: [String]) {
        guard objects.count == keys.count else { return }

        for (object, key) in zip(objects, keys) {
            cache.save(object, for: key, expiration: 1800) // 30 minutes for preloaded data
        }
    }

    func invalidate(matching pattern: String) {
        // Invalidate cache entries matching a pattern
        // This would require maintaining a key index
        debugPrint("Cache invalidation for pattern: \(pattern)")
    }
}

// MARK: - Null Cache (for testing)
final class NullCache: CacheProtocol {
    func save<T: Codable>(_ object: T, for key: String, expiration: TimeInterval) {}
    func load<T: Codable>(_ type: T.Type, for key: String) -> T? { return nil }
    func remove(for key: String) {}
    func removeExpired() {}
    func clearAll() {}
    func exists(for key: String) -> Bool { return false }
    func age(for key: String) -> TimeInterval? { return nil }
}