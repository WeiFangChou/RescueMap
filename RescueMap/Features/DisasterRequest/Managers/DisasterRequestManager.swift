//
//  DisasterRequestManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import Combine
import UIKit
import CoreLocation

// MARK: - Disaster Request Manager
@MainActor
class DisasterRequestManager: ObservableObject {
    static let shared = DisasterRequestManager()

    @Published var disasterRequests: [DisasterRequest] = []
    @Published var myRequests: [DisasterRequest] = []
    @Published var isLoading = false
    @Published var lastError: NetworkError?

    private let userDefaults = UserDefaults.standard
    private let requestsKey = "DISASTER_REQUESTS_CACHE"
    private let myRequestsKey = "MY_DISASTER_REQUESTS_CACHE"
    private let lastSyncKey = "LAST_DISASTER_REQUESTS_SYNC"

    // 智能同步控制
    private var autoSyncTimer: AnyCancellable?
    private var lastDataUpdateTime: Date?
    private let syncInterval: TimeInterval = 900 // 15分鐘
    private let minSyncInterval: TimeInterval = 300 // 最短5分鐘間隔

    // 內存快取策略
    private var memoryCache: [String: Any] = [:]
    private var pendingSaves: Set<String> = []
    private let cacheQueue = DispatchQueue(label: "com.rescuemap.cache", qos: .utility)
    private let batchSaveInterval: TimeInterval = 5.0 // 5秒批量保存一次

    var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization
    private init() {
        loadCachedData()
        setupAutoSync()
    }

    deinit {
        autoSyncTimer?.cancel()
        cancellables.removeAll()
    }

    // MARK: - Public Methods

    /// 創建新的救災要求
    func createRequest(_ request: DisasterRequest) -> AnyPublisher<DisasterRequest, NetworkError> {
        isLoading = true
        lastError = nil

        let parameters = createRequestParameters(from: request)

        debugPrint("🆘 創建救災要求: \(request.title)")

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.disasterRequests,
            parameters: parameters,
            responseType: DisasterRequestResponse.self
        )
        .map { response -> DisasterRequest in
            var updatedRequest = request
            if let serverRequest = response.data {
                updatedRequest = serverRequest
            }
            return updatedRequest
        }
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] createdRequest in
                self?.addToMyRequests(createdRequest)
                self?.isLoading = false
            },
            receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                    debugPrint("❌ 創建救災要求失敗: \(error.localizedDescription)")
                }
            }
        )
        .eraseToAnyPublisher()
    }

    /// 獲取所有救災要求
    func fetchAllRequests() -> AnyPublisher<[DisasterRequest], NetworkError> {
        isLoading = true
        lastError = nil

        debugPrint("📋 獲取所有救災要求")

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.disasterRequests,
            responseType: DisasterRequestListResponse.self
        )
        .map { response in
            return response.data?.items ?? []
        }
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] requests in
                self?.disasterRequests = requests
                self?.saveCachedRequests(requests)
                self?.updateLastSyncTime()
                self?.lastError = nil  // 清除錯誤狀態，即使結果為空
                self?.isLoading = false
                debugPrint("📋 獲取到 \(requests.count) 個救災要求")
            },
            receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                    debugPrint("❌ 獲取救災要求失敗: \(error.localizedDescription)")
                }
            }
        )
        .eraseToAnyPublisher()
    }

    /// 獲取我的救災要求
    func fetchMyRequests() -> AnyPublisher<[DisasterRequest], NetworkError> {
        isLoading = true
        lastError = nil

        guard let deviceId = DeviceManager.shared.deviceId else {
            return Fail(error: NetworkError.unauthorized)
                .eraseToAnyPublisher()
        }

        debugPrint("📋 獲取我的救災要求")

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.myRequests,
            responseType: DisasterRequestListResponse.self
        )
        .map { response in
            return response.data?.items ?? []
        }
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] requests in
                self?.myRequests = requests
                self?.saveCachedMyRequests(requests)
                self?.lastError = nil  // 清除錯誤狀態，即使結果為空
                self?.isLoading = false
                debugPrint("📋 獲取到 \(requests.count) 個我的救災要求")
            },
            receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                    debugPrint("❌ 獲取我的救災要求失敗: \(error.localizedDescription)")
                }
            }
        )
        .eraseToAnyPublisher()
    }

    /// 更新救災要求狀態
    func updateRequestStatus(requestId: Int, status: RequestStatus) -> AnyPublisher<DisasterRequest, NetworkError> {
        let parameters = ["status": status.rawValue]

        return NetworkManager.shared.put(
            endpoint: APIConstants.Endpoints.disasterRequest(id: String(requestId)),
            parameters: parameters,
            responseType: DisasterRequestResponse.self
        )
        .map { response in
            return response.data ?? DisasterRequest(
                title: "", description: "", priority: .normal,
                location: RequestLocation(coordinate: LocationCoordinate(latitude: 0, longitude: 0), address: "", city: ""),
                requiredSkills: [], contactMethod: .app, creatorDeviceId: ""
            )
        }
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] updatedRequest in
                self?.updateRequestInLists(updatedRequest)
                debugPrint("✅ 更新救災要求狀態: \(updatedRequest.title) -> \(status.rawValue)")
            }
        )
        .eraseToAnyPublisher()
    }

    /// 刪除救災要求
    func deleteRequest(requestId: Int) -> AnyPublisher<EmptyResponse, NetworkError> {
        return NetworkManager.shared.delete(
            endpoint: APIConstants.Endpoints.disasterRequest(id: String(requestId)),
            responseType: EmptyResponse.self
        )
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] _ in
                self?.removeRequestFromLists(requestId: requestId)
                debugPrint("🗑️ 刪除救災要求: \(requestId)")
            }
        )
        .eraseToAnyPublisher()
    }

    /// 搜尋救災要求
    func searchRequests(
        query: String? = nil,
        priority: RequestPriority? = nil,
        skills: [VolunteerSkill.SkillCategory]? = nil,
        location: CLLocationCoordinate2D? = nil,
        radius: Double? = nil
    ) -> AnyPublisher<[DisasterRequest], NetworkError> {

        var parameters: [String: Any] = [:]

        if let query = query, !query.isEmpty {
            parameters["query"] = query
        }

        if let priority = priority {
            parameters[APIConstants.Parameters.Query.priority] = priority.rawValue
        }

        if let skills = skills, !skills.isEmpty {
            parameters[APIConstants.Parameters.Query.skills] = skills.map { $0.rawValue }
        }

        if let location = location {
            parameters["latitude"] = location.latitude
            parameters["longitude"] = location.longitude
        }

        if let radius = radius {
            parameters[APIConstants.Parameters.Query.radius] = radius
        }

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.disasterRequests,
            parameters: parameters,
            responseType: DisasterRequestListResponse.self
        )
        .map { response in
            return response.data?.items ?? []
        }
        .eraseToAnyPublisher()
    }

    /// 獲取特定要求的志工回應
    func getVolunteerResponses(for requestId: Int, page: Int = 1, pageSize: Int = 20) -> AnyPublisher<[VolunteerResponse], NetworkError> {
        let parameters = [
            "page": page,
            "page_size": pageSize
        ]

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.requestResponses(requestId: String(requestId)),
            parameters: parameters,
            responseType: VolunteerResponseListResponse.self
        )
        .map { response in
            return response.data?.items ?? []
        }
        .eraseToAnyPublisher()
    }

    /// 提交志工回應
    func submitVolunteerResponse(_ request: CreateVolunteerResponseRequest) -> AnyPublisher<VolunteerResponse, NetworkError> {
        debugPrint("🙋 提交志工回應: \(request.volunteerName)")

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.volunteerResponses,
            parameters: request,
            responseType: VolunteerResponseResponse.self
        )
        .map { response in
            guard let volunteerResponse = response.data else {
                throw NetworkError.invalidData
            }
            return volunteerResponse
        }
        .mapError { error in
            if let networkError = error as? NetworkError {
                return networkError
            }
            return NetworkError.unknown(error)
        }
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    /// 獲取志工聯絡資訊（僅限請求擁有者）
    func getVolunteerContactInfo(for requestId: Int) -> AnyPublisher<[VolunteerContact], NetworkError> {
        debugPrint("📞 獲取志工聯絡資訊: 請求ID \(requestId)")

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.volunteerContact(requestId: String(requestId)),
            responseType: VolunteerContactResponse.self
        )
        .map { response in
            return response.data ?? []
        }
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    /// 本地篩選方法
    func filterRequests(
        priority: RequestPriority? = nil,
        status: RequestStatus? = nil,
        skills: [VolunteerSkill.SkillCategory]? = nil
    ) -> [DisasterRequest] {
        return disasterRequests.filter { request in
            if let priority = priority, request.priority != priority {
                return false
            }

            if let status = status, request.status != status {
                return false
            }

            if let skills = skills, !skills.isEmpty {
                let hasMatchingSkill = skills.contains { skill in
                    request.requiredSkills.contains(skill.rawValue)
                }
                if !hasMatchingSkill {
                    return false
                }
            }

            return true
        }
    }

    /// 取得高優先級要求
    func getHighPriorityRequests() -> [DisasterRequest] {
        return disasterRequests
            .filter { $0.priority == .emergency || $0.priority == .urgent }
            .sorted { $0.priority.sortOrder > $1.priority.sortOrder }
    }

    /// 同步數據（手動刷新）
    func syncData() {
        forceSyncData()
    }

    /// 強制同步數據（忽略時間限制，用於重試）
    func forceSyncData() {
        // 清除之前的錯誤狀態
        lastError = nil

        // 檢查網路狀態，但如果是手動重試則顯示錯誤而不是靜默跳過
        guard NetworkManager.shared.isConnected else {
            lastError = NetworkError.networkUnavailable
            #if DEBUG
            debugPrint("📵 網路連接失敗")
            #endif
            return
        }

        lastDataUpdateTime = Date()

        Publishers.Zip(fetchAllRequests(), fetchMyRequests())
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure(let error) = completion {
                        self?.lastError = error
                        #if DEBUG
                        debugPrint("❌ 數據同步失敗: \(error.localizedDescription)")
                        #endif
                    } else {
                        self?.lastError = nil
                        #if DEBUG
                        debugPrint("✅ 數據同步完成")
                        #endif
                    }
                },
                receiveValue: { _, _ in
                    // 兩個請求都完成
                }
            )
            .store(in: &cancellables)
    }

    /// 自動同步（帶時間限制檢查）
    private func autoSyncData() {
        // 檢查是否過於頻繁
        if let lastUpdate = lastDataUpdateTime,
           Date().timeIntervalSince(lastUpdate) < minSyncInterval {
            #if DEBUG
            debugPrint("⏭️ 跳過同步：間隔過短")
            #endif
            return
        }

        forceSyncData()
    }

    // MARK: - Private Methods

    private func createRequestParameters(from request: DisasterRequest) -> [String: Any] {
        var parameters: [String: Any] = [
            APIConstants.Parameters.DisasterRequest.title: request.title,
            APIConstants.Parameters.DisasterRequest.description: request.description,
            APIConstants.Parameters.DisasterRequest.priority: request.priority.rawValue,
            APIConstants.Parameters.DisasterRequest.contactMethod: request.contactMethod.rawValue,
            APIConstants.Parameters.DisasterRequest.requiredSkills: request.requiredSkills
        ]

        // 位置資訊 - 只包含API支援的欄位
        parameters[APIConstants.Parameters.DisasterRequest.location] = [
            "latitude": request.location.coordinate.latitude,
            "longitude": request.location.coordinate.longitude,
            "address": request.location.address
        ]

        // TODO: 以下欄位目前API不支援，可以在未來API更新後啟用
        // - maxVolunteers
        // - estimatedDuration
        // - notes
        // - city, district, landmark in location

        return parameters
    }

    private func addToMyRequests(_ request: DisasterRequest) {
        myRequests.append(request)
        saveCachedMyRequests(myRequests)
    }

    private func updateRequestInLists(_ updatedRequest: DisasterRequest) {
        // 更新主列表
        if let index = disasterRequests.firstIndex(where: { $0.id == updatedRequest.id }) {
            disasterRequests[index] = updatedRequest
        }

        // 更新我的要求列表
        if let index = myRequests.firstIndex(where: { $0.id == updatedRequest.id }) {
            myRequests[index] = updatedRequest
        }

        saveCachedRequests(disasterRequests)
        saveCachedMyRequests(myRequests)
    }

    private func removeRequestFromLists(requestId: Int) {
        disasterRequests.removeAll { $0.apiId == requestId }
        myRequests.removeAll { $0.apiId == requestId }

        saveCachedRequests(disasterRequests)
        saveCachedMyRequests(myRequests)
    }

    private func loadCachedData() {
        // 載入一般要求
        if let data = userDefaults.data(forKey: requestsKey) {
            do {
                disasterRequests = try JSONDecoder.apiDecoder.decode([DisasterRequest].self, from: data)
                debugPrint("📋 載入快取的救災要求: \(disasterRequests.count) 筆")
            } catch {
                debugPrint("❌ 載入救災要求快取失敗: \(error)")
            }
        }

        // 載入我的要求
        if let data = userDefaults.data(forKey: myRequestsKey) {
            do {
                myRequests = try JSONDecoder.apiDecoder.decode([DisasterRequest].self, from: data)
                debugPrint("📋 載入快取的我的要求: \(myRequests.count) 筆")
            } catch {
                debugPrint("❌ 載入我的要求快取失敗: \(error)")
            }
        }

        // 如果沒有快取數據，初始化空數組
        if disasterRequests.isEmpty {
            debugPrint("📋 無快取數據，將透過 API 載入救災要求")
        }
    }

    private func saveCachedRequests(_ requests: [DisasterRequest]) {
        scheduleBatchSave(key: requestsKey, data: requests)
    }

    private func saveCachedMyRequests(_ requests: [DisasterRequest]) {
        scheduleBatchSave(key: myRequestsKey, data: requests)
    }

    // 批量保存機制 - 專門針對 DisasterRequest 陣列
    private func scheduleBatchSave(key: String, data: [DisasterRequest]) {
        cacheQueue.async { [weak self] in
            guard let self = self else { return }

            // 更新內存快取 (使用主線程)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.memoryCache[key] = data
                self.pendingSaves.insert(key)

                // 延遲批量保存到 UserDefaults
                DispatchQueue.main.asyncAfter(deadline: .now() + self.batchSaveInterval) {
                    self.flushPendingSaves()
                }
            }
        }
    }

    private func flushPendingSaves() {
        cacheQueue.async { [weak self] in
            guard let self = self else { return }

            for key in self.pendingSaves {
                if let data = self.memoryCache[key] as? [DisasterRequest] {
                    do {
                        let encodedData = try JSONEncoder.apiEncoder.encode(data)
                        DispatchQueue.main.async {
                            self.userDefaults.set(encodedData, forKey: key)
                        }
                    } catch {
                        #if DEBUG
                        DispatchQueue.main.async {
                            debugPrint("❌ 儲存快取失敗 \(key): \(error)")
                        }
                        #endif
                    }
                }
            }

            self.pendingSaves.removeAll()
        }
    }

    private func updateLastSyncTime() {
        userDefaults.set(Date().timeIntervalSince1970, forKey: lastSyncKey)
    }

    private func setupAutoSync() {
        // 停止之前的定時器
        autoSyncTimer?.cancel()

        // 定期自動同步（每15分鐘）
        autoSyncTimer = Timer.publish(every: syncInterval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.performSmartSync()
            }

        // 應用進入前台時同步
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main) // 防抖
            .sink { [weak self] _ in
                self?.performSmartSync()
            }
            .store(in: &cancellables)
    }

    private func performSmartSync() {
        // 只有在應用活躍時才同步
        guard UIApplication.shared.applicationState == .active else {
            return
        }

        // 檢查是否有待處理的緊急要求
        let hasUrgentRequests = disasterRequests.contains {
            $0.priority == .emergency && $0.status == .pending
        }

        // 根據是否有緊急要求調整同步頻率
        if hasUrgentRequests {
            syncData()
        } else {
            // 只有在數據較舊時才同步
            let lastSync = userDefaults.double(forKey: lastSyncKey)
            let timeSinceLastSync = Date().timeIntervalSince1970 - lastSync

            if timeSinceLastSync > syncInterval {
                syncData()
            }
        }
    }
}

// MARK: - Additional Response Models (others are in DisasterRequestModels.swift)
struct VolunteerResponseListResponse: Codable {
    let success: Bool
    let data: [VolunteerResponse]?
    let message: String?
}
