//
//  KMZManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation
import Combine

class KMZManager: ObservableObject {
    static let shared = KMZManager()

    @Published var isUpdating = false
    @Published var lastUpdateDate: Date?
    @Published var currentVersion: String?

    private let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    private let userDefaults = UserDefaults.standard

    private let versionKey = "KMZ_VERSION"
    private let lastUpdateKey = "KMZ_LAST_UPDATE"

    private init() {
        loadCurrentVersion()
    }

    // MARK: - Public Methods

    func checkForUpdates(remoteURL: String) async -> Bool {
        guard let url = URL(string: remoteURL) else { return false }

        do {
            // 使用 HEAD 請求獲取檔案資訊，不下載檔案內容
            var request = URLRequest(url: url)
            request.httpMethod = "HEAD"

            let (_, response) = try await URLSession.shared.data(for: request)

            if let httpResponse = response as? HTTPURLResponse,
               let lastModifiedString = httpResponse.value(forHTTPHeaderField: "Last-Modified") {

                // 解析 Last-Modified 標頭
                let formatter = DateFormatter()
                formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
                formatter.locale = Locale(identifier: "en_US_POSIX")

                if let remoteModifiedDate = formatter.date(from: lastModifiedString) {
                    debugPrint("🗓️ 遠端檔案修改時間: \(lastModifiedString)")

                    // 比較與本地版本
                    if let localVersion = currentVersion,
                       let localDate = parseVersionDate(localVersion) {
                        let hasUpdate = remoteModifiedDate > localDate
                        debugPrint("📅 本地版本時間: \(localDate)")
                        debugPrint("📅 遠端版本時間: \(remoteModifiedDate)")
                        debugPrint("🔄 需要更新: \(hasUpdate)")
                        return hasUpdate
                    } else {
                        // 沒有本地版本，視為需要更新
                        debugPrint("📭 沒有本地版本，建議下載")
                        return true
                    }
                }
            }

            // 如果無法獲取 Last-Modified，回退到檔案大小比較
            debugPrint("⚠️ 無法獲取檔案修改時間，使用檔案大小比較")
            let contentLength = response.expectedContentLength
            let newVersion = "\(contentLength)"
            return newVersion != currentVersion

        } catch {
            debugPrint("檢查更新失敗: \(error)")
            return false
        }
    }

    private func parseVersionDate(_ version: String) -> Date? {
        // 解析儲存的版本字串中的日期
        if version.contains("_") {
            // 舊格式：fileSize_timestamp
            let components = version.split(separator: "_")
            if components.count >= 2, let timestamp = Double(components[1]) {
                return Date(timeIntervalSince1970: timestamp)
            }
        } else if let timestamp = Double(version) {
            // 新格式：直接是 timestamp
            return Date(timeIntervalSince1970: timestamp)
        }
        return nil
    }

    func downloadKMZ(from remoteURL: String) async -> Result<URL, Error> {
        guard let url = URL(string: remoteURL) else {
            return .failure(KMZError.invalidURL)
        }

        await MainActor.run {
            isUpdating = true
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)

            // 嘗試獲取檔案修改時間作為版本號
            var version: String
            if let httpResponse = response as? HTTPURLResponse,
               let lastModifiedString = httpResponse.value(forHTTPHeaderField: "Last-Modified") {
                let formatter = DateFormatter()
                formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
                formatter.locale = Locale(identifier: "en_US_POSIX")
                if let modifiedDate = formatter.date(from: lastModifiedString) {
                    version = "\(modifiedDate.timeIntervalSince1970)"
                    debugPrint("📅 使用遠端檔案修改時間作為版本: \(lastModifiedString)")
                } else {
                    version = "\(Date().timeIntervalSince1970)"
                    debugPrint("⚠️ 無法解析修改時間，使用下載時間")
                }
            } else {
                version = "\(Date().timeIntervalSince1970)"
                debugPrint("⚠️ 無法獲取檔案修改時間，使用下載時間")
            }

            // 儲存到 Documents 目錄
            let fileName = "downloaded_map_\(version).kmz"
            let fileURL = documentsURL.appendingPathComponent(fileName)

            try data.write(to: fileURL)

            // 更新版本資訊
            await MainActor.run {
                currentVersion = version
                lastUpdateDate = Date()
                isUpdating = false
            }

            saveVersionInfo(version: version)

            return .success(fileURL)

        } catch {
            await MainActor.run {
                isUpdating = false
            }
            return .failure(error)
        }
    }

    func getLocalKMZURL() -> URL? {
        // 優先使用下載的檔案
        if let version = currentVersion {
            let fileName = "downloaded_map_\(version).kmz"
            let fileURL = documentsURL.appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                debugPrint("🎯 使用已下載的檔案: \(fileName)")
                return fileURL
            } else {
                debugPrint("⚠️ 下載檔案不存在: \(fileName)")
            }
        } else {
            debugPrint("📭 沒有下載版本記錄")
        }

        // 回退到 bundle 中的檔案
        if let bundleURL = Bundle.main.url(forResource: "googlemap", withExtension: "kmz") {
            debugPrint("📦 回退使用 Bundle 檔案: googlemap.kmz")
            return bundleURL
        } else {
            debugPrint("❌ Bundle 檔案也不存在")
            return nil
        }
    }

    func cleanOldFiles() {
        do {
            let contents = try FileManager.default.contentsOfDirectory(at: documentsURL, includingPropertiesForKeys: nil)
            let kmzFiles = contents.filter { $0.pathExtension == "kmz" && $0.lastPathComponent.hasPrefix("downloaded_map_") }

            // 保留最新的檔案，刪除舊的
            if kmzFiles.count > 1 {
                let sortedFiles = kmzFiles.sorted { file1, file2 in
                    let date1 = (try? file1.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date.distantPast
                    let date2 = (try? file2.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date.distantPast
                    return date1 > date2
                }

                for file in sortedFiles.dropFirst() {
                    try FileManager.default.removeItem(at: file)
                    debugPrint("已刪除舊檔案: \(file.lastPathComponent)")
                }
            }
        } catch {
            debugPrint("清理舊檔案失敗: \(error)")
        }
    }

    // MARK: - Private Methods

    private func loadCurrentVersion() {
        currentVersion = userDefaults.string(forKey: versionKey)
        if let timestamp = userDefaults.object(forKey: lastUpdateKey) as? Date {
            lastUpdateDate = timestamp
        }
    }

    private func saveVersionInfo(version: String) {
        userDefaults.set(version, forKey: versionKey)
        userDefaults.set(Date(), forKey: lastUpdateKey)
    }
}

// MARK: - Error Types
enum KMZError: LocalizedError {
    case invalidURL
    case downloadFailed
    case fileWriteFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "無效的 URL"
        case .downloadFailed:
            return "下載失敗"
        case .fileWriteFailed:
            return "檔案寫入失敗"
        }
    }
}
