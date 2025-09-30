//
//  IconCacheManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation
import UIKit

class IconCacheManager {
    static let shared = IconCacheManager()

    private let memoryCache = NSCache<NSString, UIImage>()
    private let fileManager = FileManager.default
    private let cacheDirectory: URL

    private init() {
        // 建立快取目錄
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        cacheDirectory = documentsURL.appendingPathComponent("IconCache")

        if !fileManager.fileExists(atPath: cacheDirectory.path) {
            try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        }

        // 設定記憶體快取限制
        memoryCache.countLimit = 100
        memoryCache.totalCostLimit = 50 * 1024 * 1024 // 50MB
    }

    // MARK: - Public Methods

    func cachedImage(for url: URL) -> UIImage? {
        let key = cacheKey(for: url)

        // 先檢查記憶體快取
        if let image = memoryCache.object(forKey: key as NSString) {
            return image
        }

        // 再檢查磁碟快取
        let fileURL = cacheDirectory.appendingPathComponent(key)
        if let data = try? Data(contentsOf: fileURL),
           let image = UIImage(data: data) {
            // 存回記憶體快取
            memoryCache.setObject(image, forKey: key as NSString)
            return image
        }

        return nil
    }

    func cacheImage(_ image: UIImage, for url: URL) {
        let key = cacheKey(for: url)

        // 存入記憶體快取
        memoryCache.setObject(image, forKey: key as NSString)

        // 存入磁碟快取
        let fileURL = cacheDirectory.appendingPathComponent(key)
        if let data = image.pngData() {
            try? data.write(to: fileURL)
        }
    }

    func downloadAndCacheImage(from url: URL) async -> UIImage? {
        // 先檢查快取
        if let cachedImage = cachedImage(for: url) {
            return cachedImage
        }

        // 下載圖片
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let image = UIImage(data: data) {
                // 快取圖片
                cacheImage(image, for: url)
                return image
            }
        } catch {
            debugPrint("圖標下載失敗: \(url) - \(error)")
        }

        return nil
    }

    func clearCache() {
        // 清空記憶體快取
        memoryCache.removeAllObjects()

        // 清空磁碟快取
        do {
            let contents = try fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil)
            for fileURL in contents {
                try fileManager.removeItem(at: fileURL)
            }
            debugPrint("圖標快取已清空")
        } catch {
            debugPrint("清空快取失敗: \(error)")
        }
    }

    func cacheSize() -> String {
        do {
            let contents = try fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: [.fileSizeKey])
            let totalSize = contents.compactMap { url in
                try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            }.reduce(0, +)

            let formatter = ByteCountFormatter()
            formatter.allowedUnits = [.useKB, .useMB]
            formatter.countStyle = .file
            return formatter.string(fromByteCount: Int64(totalSize))
        } catch {
            return "未知"
        }
    }

    // MARK: - Private Methods

    private func cacheKey(for url: URL) -> String {
        return url.absoluteString.data(using: .utf8)?.base64EncodedString() ?? "unknown"
    }
}
