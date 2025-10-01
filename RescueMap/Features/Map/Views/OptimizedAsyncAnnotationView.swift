//
//  OptimizedAsyncAnnotationView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import UIKit
import MapKit

// MARK: - Image Cache Manager
class ImageCacheManager {
    static let shared = ImageCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    private let fileManager = FileManager.default
    private var downloadTasks: [URL: URLSessionDataTask] = [:]

    private init() {
        cache.countLimit = 100 // 最多快取 100 張圖片
        cache.totalCostLimit = 50 * 1024 * 1024 // 50MB 記憶體限制
    }

    func cachedImage(for key: String) -> UIImage? {
        return cache.object(forKey: NSString(string: key))
    }

    func setCachedImage(_ image: UIImage, for key: String) {
        cache.setObject(image, forKey: NSString(string: key))
    }

    func loadImage(from url: URL, completion: @escaping (UIImage?) -> Void) {
        let cacheKey = url.absoluteString

        // 檢查快取
        if let cachedImage = cachedImage(for: cacheKey) {
            completion(cachedImage)
            return
        }

        // 取消之前的任務
        downloadTasks[url]?.cancel()

        // 開始下載
        let task = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            defer {
                self?.downloadTasks.removeValue(forKey: url)
            }

            guard let data = data,
                  error == nil,
                  let image = UIImage(data: data) else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }

            // 快取圖片
            self?.setCachedImage(image, for: cacheKey)

            DispatchQueue.main.async {
                completion(image)
            }
        }

        downloadTasks[url] = task
        task.resume()
    }

    func cancelDownload(for url: URL) {
        downloadTasks[url]?.cancel()
        downloadTasks.removeValue(forKey: url)
    }
}

// MARK: - Optimized Async Annotation View
class OptimizedAsyncAnnotationView: MKAnnotationView {
    private var currentImageURL: URL?
    private static let defaultSize = CGSize(width: 32, height: 32)

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setupView()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setupView()
    }

    private func setupView() {
        frame = CGRect(origin: .zero, size: Self.defaultSize)
        centerOffset = CGPoint(x: 0, y: -frame.size.height / 2)
        canShowCallout = true

        // 設置預設圖標
        image = createDefaultIcon()
    }

    func configureIcon(iconURL: URL?, iconName: String?) {
        // 如果有 URL，優先使用 URL
        if let url = iconURL {
            loadIcon(from: url)
        }
        // 其次使用 iconName
        else if let iconName = iconName {
            loadIcon(named: iconName)
        }
        // 否則使用預設圖標
        else {
            image = createDefaultIcon()
        }
    }

    func configureInfoButton(hasDescription: Bool) {
        if hasDescription {
            let infoButton = UIButton(type: .detailDisclosure)
            infoButton.tintColor = .systemBlue
            rightCalloutAccessoryView = infoButton
        } else {
            rightCalloutAccessoryView = nil
        }
    }

    private func loadIcon(from url: URL) {
        // 如果是相同的 URL，不重複載入
        if currentImageURL == url { return }

        currentImageURL = url

        if url.isFileURL {
            // 本地檔案
            loadLocalIcon(from: url)
        } else {
            // 遠端檔案
            loadRemoteIcon(from: url)
        }
    }

    private func loadIcon(named iconName: String) {
        currentImageURL = nil

        if let bundleImage = UIImage(named: iconName) {
            image = resizeImage(bundleImage, to: Self.defaultSize)
        } else {
            image = createErrorIcon()
        }
    }

    private func loadLocalIcon(from url: URL) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let data = try? Data(contentsOf: url),
                  let localImage = UIImage(data: data) else {
                DispatchQueue.main.async {
                    self?.image = self?.createErrorIcon()
                }
                return
            }

            let resizedImage = self?.resizeImage(localImage, to: Self.defaultSize)

            DispatchQueue.main.async {
                // 確保還是同一個 URL（防止快速切換）
                if self?.currentImageURL == url {
                    self?.image = resizedImage
                }
            }
        }
    }

    private func loadRemoteIcon(from url: URL) {
        // 先設置載入中圖標
        image = createLoadingIcon()

        ImageCacheManager.shared.loadImage(from: url) { [weak self] downloadedImage in
            // 確保還是同一個 URL（防止快速切換）
            guard self?.currentImageURL == url else { return }

            if let downloadedImage = downloadedImage {
                self?.image = self?.resizeImage(downloadedImage, to: Self.defaultSize)
            } else {
                self?.image = self?.createErrorIcon()
            }
        }
    }

    private func resizeImage(_ image: UIImage, to targetSize: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private func createDefaultIcon() -> UIImage? {
        return UIImage(systemName: "mappin.circle.fill")?
            .withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
    }

    private func createLoadingIcon() -> UIImage? {
        return UIImage(systemName: "arrow.2.circlepath.circle")?
            .withTintColor(.systemGray, renderingMode: .alwaysOriginal)
    }

    private func createErrorIcon() -> UIImage? {
        return UIImage(systemName: "exclamationmark.triangle.fill")?
            .withTintColor(.systemOrange, renderingMode: .alwaysOriginal)
    }

    override func prepareForReuse() {
        super.prepareForReuse()

        // 取消當前下載任務
        if let url = currentImageURL {
            ImageCacheManager.shared.cancelDownload(for: url)
        }

        currentImageURL = nil
        image = createDefaultIcon()
    }
}