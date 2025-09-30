//
//  KMZLoader.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//


import SwiftUI
import MapKit
import ZIPFoundation // 需要添加 ZIPFoundation


// MARK: - KMZ + KML Loader
class KMZLoader {
    let kmzURL: URL
    var extractionFolder: URL?
    
    init(kmzURL: URL) { self.kmzURL = kmzURL }
    
    func loadKML() -> Data? {
        // 建立臨時資料夾
        let tmp = FileManager.default.temporaryDirectory
        let folder = tmp.appendingPathComponent(UUID().uuidString)
        debugPrint("🗂️ 建立臨時解壓目錄: \(folder)")

        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            extractionFolder = folder

            // 解壓 KMZ (ZIP)
            debugPrint("📦 開始解壓 KMZ: \(kmzURL)")
            try FileManager.default.unzipItem(at: kmzURL, to: folder)

            // 列出解壓後的檔案
            let contents = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            debugPrint("📋 解壓後的檔案:")
            for file in contents {
                debugPrint("   - \(file.lastPathComponent)")
            }

            // 找 doc.kml 或任何 .kml 檔案
            if let kmlURL = contents.first(where: { $0.pathExtension.lowercased() == "kml" }) {
                debugPrint("✅ 找到 KML 檔案: \(kmlURL.lastPathComponent)")
                return try Data(contentsOf: kmlURL)
            } else {
                debugPrint("❌ 未找到 KML 檔案")
            }
        } catch {
            debugPrint("❌ 解壓 KMZ 失敗:", error)
        }
        return nil
    }
    
    func localFileURL(for relativePath: String) -> URL? {
        guard let folder = extractionFolder else {
            debugPrint("❌ extractionFolder 為 nil，無法找到本地檔案: \(relativePath)")
            return nil
        }

        let fileURL = folder.appendingPathComponent(relativePath)
        debugPrint("🔍 檢查本地檔案: \(relativePath)")
        debugPrint("   完整路徑: \(fileURL.path)")

        if FileManager.default.fileExists(atPath: fileURL.path) {
            debugPrint("   ✅ 檔案存在")
            return fileURL
        } else {
            debugPrint("   ❌ 檔案不存在")
            // 列出目錄內容以便調試
            if let contents = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
                debugPrint("   目錄內容:")
                for file in contents {
                    debugPrint("     - \(file.lastPathComponent)")
                }
            }
            return nil
        }
    }
}
