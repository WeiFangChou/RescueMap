//
//  BaseManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  基礎 Manager 協定和實作，減少重複程式碼

import Foundation
import Combine

// MARK: - Manager Protocol
protocol ManagerProtocol: ObservableObject {
    associatedtype DataType: Codable

    var isLoading: Bool { get set }
    var lastError: NetworkError? { get set }
    var cancellables: Set<AnyCancellable> { get set }
}

// MARK: - Cache Manager Protocol
protocol CacheManagerProtocol {
    associatedtype DataType: Codable

    func loadFromCache(key: String) -> DataType?
    func saveToCache(_ data: DataType, key: String)
    func clearCache(key: String)
    func getCacheAge(key: String) -> TimeInterval?
}

// MARK: - Base Manager
@MainActor
class BaseManager<T: Codable>: ObservableObject {
    @Published var isLoading = false
    @Published var lastError: NetworkError?
    @Published var data: [T] = []

    internal var cancellables = Set<AnyCancellable>()
    internal let userDefaults = UserDefaults.standard
    internal let cacheKey: String
    internal let cacheExpirationTime: TimeInterval

    // 快取相關
    private let cacheQueue = DispatchQueue(label: "com.rescuemap.cache", qos: .utility)
    private var memoryCache: [String: Any] = [:]
    private var lastSyncTime: Date?

    init(cacheKey: String, cacheExpirationTime: TimeInterval = 900) { // 預設 15 分鐘
        self.cacheKey = cacheKey
        self.cacheExpirationTime = cacheExpirationTime
        loadCachedData()
    }

    // MARK: - Public Methods

    /// 載入快取資料
    func loadCachedData() {
        if let cachedData = loadFromCache() {
            self.data = cachedData
            debugPrint("📦 載入快取資料: \(cachedData.count) 筆")
        }
    }

    /// 清除所有資料和錯誤
    func clearAll() {
        data.removeAll()
        lastError = nil
        isLoading = false
        clearCache()
    }

    /// 檢查是否需要同步
    func shouldSync() -> Bool {
        guard let lastSync = lastSyncTime else { return true }
        return Date().timeIntervalSince(lastSync) > cacheExpirationTime
    }

    // MARK: - Cache Operations

    internal func loadFromCache() -> [T]? {
        guard let data = userDefaults.data(forKey: cacheKey) else { return nil }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([T].self, from: data)
        } catch {
            debugPrint("❌ 載入快取失敗: \(error)")
            return nil
        }
    }

    internal func saveToCache(_ items: [T]) {
        cacheQueue.async { [weak self] in
            guard let self = self else { return }

            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(items)
                self.userDefaults.set(data, forKey: self.cacheKey)
                self.lastSyncTime = Date()
                debugPrint("💾 儲存快取: \(items.count) 筆")
            } catch {
                debugPrint("❌ 儲存快取失敗: \(error)")
            }
        }
    }

    internal func clearCache() {
        userDefaults.removeObject(forKey: cacheKey)
        memoryCache.removeAll()
        lastSyncTime = nil
        debugPrint("🗑️ 清除快取: \(cacheKey)")
    }

    // MARK: - Network Request Helpers

    /// 處理網路請求的共同邏輯
    func performRequest<Response: Codable>(
        request: () -> AnyPublisher<Response, NetworkError>,
        onSuccess: @escaping (Response) -> Void,
        onFailure: ((NetworkError) -> Void)? = nil
    ) {
        isLoading = true
        lastError = nil

        request()
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    self?.isLoading = false
                    if case .failure(let error) = completion {
                        self?.lastError = error
                        onFailure?(error)
                        debugPrint("❌ 請求失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { [weak self] response in
                    self?.isLoading = false
                    onSuccess(response)
                }
            )
            .store(in: &cancellables)
    }

    /// 處理分頁請求
    func performPaginatedRequest(
        request: () -> AnyPublisher<PaginatedData<T>, NetworkError>,
        page: Int,
        append: Bool = false
    ) {
        performRequest(
            request: request,
            onSuccess: { [weak self] response in
                if append && page > 1 {
                    self?.data.append(contentsOf: response.items)
                } else {
                    self?.data = response.items
                }
                self?.saveToCache(self?.data ?? [])
            }
        )
    }
}

// MARK: - State Management Protocol
protocol StateManageable {
    var isLoading: Bool { get set }
    var lastError: NetworkError? { get set }

    func startLoading()
    func stopLoading()
    func setError(_ error: NetworkError?)
    func clearError()
}

// MARK: - Default State Management Implementation
extension BaseManager: StateManageable {
    func startLoading() {
        isLoading = true
        clearError()
    }

    func stopLoading() {
        isLoading = false
    }

    func setError(_ error: NetworkError?) {
        lastError = error
        stopLoading()
    }

    func clearError() {
        lastError = nil
    }
}

// MARK: - Combine Extensions
extension BaseManager {
    /// 創建一個自動管理載入狀態的 Publisher
    func managedPublisher<Output>(
        from publisher: AnyPublisher<Output, NetworkError>
    ) -> AnyPublisher<Output, NetworkError> {
        return publisher
            .handleEvents(
                receiveSubscription: { _ in self.startLoading() },
                receiveCompletion: { completion in
                    self.stopLoading()
                    if case .failure(let error) = completion {
                        self.setError(error)
                    }
                },
                receiveCancel: { self.stopLoading() }
            )
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }
}