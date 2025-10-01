//
//  PermissionManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import Combine

// MARK: - 權限類型
enum PermissionType: String, CaseIterable, Codable {
    case viewVolunteerContacts = "view_volunteer_contacts"
    case contactVolunteers = "contact_volunteers"
    case viewDisasterRequests = "view_disaster_requests"
    case createDisasterRequests = "create_disaster_requests"
    case moderateContent = "moderate_content"

    var description: String {
        switch self {
        case .viewVolunteerContacts:
            return "查看志工聯絡資訊"
        case .contactVolunteers:
            return "聯絡志工"
        case .viewDisasterRequests:
            return "查看救災要求"
        case .createDisasterRequests:
            return "創建救災要求"
        case .moderateContent:
            return "內容管理"
        }
    }
}

// MARK: - 權限請求模型
struct PermissionRequest: Identifiable, Codable {
    let id = UUID()
    let requesterDeviceId: String
    let permissionType: PermissionType
    let targetResourceId: String? // 例如志工ID或救災要求ID
    let reason: String
    let requestedAt = Date()
    var status: PermissionRequestStatus = .pending
    var reviewedAt: Date?
    var reviewedBy: String?
    var reviewNotes: String?
}

enum PermissionRequestStatus: String, CaseIterable, Codable {
    case pending = "pending"
    case approved = "approved"
    case denied = "denied"
    case expired = "expired"

    var description: String {
        switch self {
        case .pending: return "待審核"
        case .approved: return "已批准"
        case .denied: return "已拒絕"
        case .expired: return "已過期"
        }
    }

    var color: String {
        switch self {
        case .pending: return "orange"
        case .approved: return "green"
        case .denied: return "red"
        case .expired: return "gray"
        }
    }
}

// MARK: - 權限管理器
class PermissionManager: ObservableObject {
    static let shared = PermissionManager()

    @Published var permissionRequests: [PermissionRequest] = []
    @Published var isLoading = false
    @Published var lastError: Error?

    private let userDefaults = UserDefaults.standard
    private let permissionRequestsKey = "PERMISSION_REQUESTS_CACHE"
    private var cancellables = Set<AnyCancellable>()

    private init() {
        loadCachedPermissionRequests()
    }

    // MARK: - 基本權限檢查

    /// 檢查是否有權限查看志工聯絡資訊
    func canViewVolunteerContacts(for disasterRequestId: UUID) -> Bool {
        guard let deviceId = DeviceManager.shared.deviceId else { return false }

        // 檢查是否為救災要求的創建者
        if let request = DisasterRequestManager.shared.disasterRequests.first(where: { $0.id == disasterRequestId }) {
            if request.creatorDeviceId == deviceId {
                return true
            }
        }

        // 檢查是否有特定權限
        return hasApprovedPermission(.viewVolunteerContacts, for: disasterRequestId.uuidString)
    }

    /// 檢查是否有權限聯絡志工
    func canContactVolunteer(volunteerId: UUID, for disasterRequestId: UUID) -> Bool {
        guard let deviceId = DeviceManager.shared.deviceId else { return false }

        // 檢查是否為救災要求的創建者
        if let request = DisasterRequestManager.shared.disasterRequests.first(where: { $0.id == disasterRequestId }) {
            if request.creatorDeviceId == deviceId {
                return true
            }
        }

        // 檢查是否有特定權限
        return hasApprovedPermission(.contactVolunteers, for: volunteerId.uuidString)
    }

    /// 檢查是否有創建救災要求的權限
    func canCreateDisasterRequest() -> Bool {
        // 基本權限：任何註冊設備都可以創建救災要求
        return DeviceManager.shared.deviceId != nil
    }

    /// 檢查是否有內容管理權限
    func canModerateContent() -> Bool {
        return hasApprovedPermission(.moderateContent)
    }

    // MARK: - 權限請求

    /// 請求權限
    func requestPermission(
        type: PermissionType,
        targetResourceId: String? = nil,
        reason: String
    ) -> AnyPublisher<PermissionRequest, NetworkError> {

        guard let deviceId = DeviceManager.shared.deviceId else {
            return Fail(error: NetworkError.unauthorized)
                .eraseToAnyPublisher()
        }

        let request = PermissionRequest(
            requesterDeviceId: deviceId,
            permissionType: type,
            targetResourceId: targetResourceId,
            reason: reason
        )

        debugPrint("🔐 請求權限: \(type.description)")

        return createPermissionRequest(request)
    }

    /// 審核權限請求
    func reviewPermissionRequest(
        requestId: UUID,
        approved: Bool,
        notes: String = ""
    ) -> AnyPublisher<PermissionRequest, NetworkError> {

        guard let deviceId = DeviceManager.shared.deviceId else {
            return Fail(error: NetworkError.unauthorized)
                .eraseToAnyPublisher()
        }

        guard canModerateContent() else {
            return Fail(error: NetworkError.unauthorized)
                .eraseToAnyPublisher()
        }

        let parameters: [String: Any] = [
            "status": approved ? "approved" : "denied",
            "reviewNotes": notes,
            "reviewedBy": deviceId
        ]

        debugPrint("⚖️ 審核權限請求: \(requestId) - \(approved ? "批准" : "拒絕")")

        return NetworkManager.shared.put(
            endpoint: APIConstants.Endpoints.permissionRequest(id: requestId.uuidString),
            parameters: parameters,
            responseType: PermissionRequestResponse.self
        )
        .map { response in
            return response.data ?? PermissionRequest(
                requesterDeviceId: "",
                permissionType: .viewVolunteerContacts,
                targetResourceId: nil,
                reason: ""
            )
        }
        .handleEvents(
            receiveOutput: { [weak self] updatedRequest in
                self?.updatePermissionRequestInCache(updatedRequest)
            }
        )
        .eraseToAnyPublisher()
    }

    /// 獲取權限請求列表
    func fetchPermissionRequests() -> AnyPublisher<[PermissionRequest], NetworkError> {
        isLoading = true

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.permissionRequests,
            responseType: PermissionRequestListResponse.self
        )
        .map { response in
            return response.data ?? []
        }
        .handleEvents(
            receiveOutput: { [weak self] requests in
                self?.permissionRequests = requests
                self?.savePermissionRequestsToCache(requests)
                self?.isLoading = false
            },
            receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                }
            }
        )
        .eraseToAnyPublisher()
    }

    // MARK: - 私有方法

    private func hasApprovedPermission(_ type: PermissionType, for resourceId: String? = nil) -> Bool {
        guard let deviceId = DeviceManager.shared.deviceId else { return false }

        return permissionRequests.contains { request in
            request.requesterDeviceId == deviceId &&
            request.permissionType == type &&
            request.status == .approved &&
            (resourceId == nil || request.targetResourceId == resourceId) &&
            !isPermissionExpired(request)
        }
    }

    private func isPermissionExpired(_ request: PermissionRequest) -> Bool {
        guard let reviewedAt = request.reviewedAt else { return false }

        // 權限有效期為 30 天
        let expirationDate = Calendar.current.date(byAdding: .day, value: 30, to: reviewedAt) ?? Date()
        return Date() > expirationDate
    }

    private func createPermissionRequest(_ request: PermissionRequest) -> AnyPublisher<PermissionRequest, NetworkError> {
        let parameters: [String: Any] = [
            "permissionType": request.permissionType.rawValue,
            "targetResourceId": request.targetResourceId ?? "",
            "reason": request.reason
        ]

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.permissionRequests,
            parameters: parameters,
            responseType: PermissionRequestResponse.self
        )
        .map { response in
            return response.data ?? request
        }
        .handleEvents(
            receiveOutput: { [weak self] createdRequest in
                self?.addPermissionRequestToCache(createdRequest)
            }
        )
        .eraseToAnyPublisher()
    }

    private func loadCachedPermissionRequests() {
        if let data = userDefaults.data(forKey: permissionRequestsKey) {
            do {
                permissionRequests = try JSONDecoder.apiDecoder.decode([PermissionRequest].self, from: data)
                debugPrint("📋 載入快取的權限請求: \(permissionRequests.count) 筆")
            } catch {
                debugPrint("❌ 載入權限請求快取失敗: \(error)")
            }
        }
    }

    private func savePermissionRequestsToCache(_ requests: [PermissionRequest]) {
        do {
            let data = try JSONEncoder.apiEncoder.encode(requests)
            userDefaults.set(data, forKey: permissionRequestsKey)
        } catch {
            debugPrint("❌ 儲存權限請求快取失敗: \(error)")
        }
    }

    private func addPermissionRequestToCache(_ request: PermissionRequest) {
        permissionRequests.append(request)
        savePermissionRequestsToCache(permissionRequests)
    }

    private func updatePermissionRequestInCache(_ updatedRequest: PermissionRequest) {
        if let index = permissionRequests.firstIndex(where: { $0.id == updatedRequest.id }) {
            permissionRequests[index] = updatedRequest
            savePermissionRequestsToCache(permissionRequests)
        }
    }
}

// MARK: - 權限錯誤
enum PermissionError: Error, LocalizedError {
    case deviceNotRegistered
    case insufficientPermissions
    case requestNotFound
    case alreadyRequested

    var errorDescription: String? {
        switch self {
        case .deviceNotRegistered:
            return "設備未註冊"
        case .insufficientPermissions:
            return "權限不足"
        case .requestNotFound:
            return "找不到權限請求"
        case .alreadyRequested:
            return "已經請求過此權限"
        }
    }
}

// MARK: - API 回應模型
struct PermissionRequestResponse: Codable {
    let success: Bool
    let data: PermissionRequest?
    let message: String?
}

struct PermissionRequestListResponse: Codable {
    let success: Bool
    let data: [PermissionRequest]?
    let message: String?
}

// MARK: - API 端點擴展
extension APIConstants.Endpoints {
    static let permissionRequests = "\(APIConstants.Environment.current)/api/permissions/requests"

    static func permissionRequest(id: String) -> String {
        return "\(permissionRequests)/\(id)"
    }
}

// MARK: - 權限便利方法
extension PermissionManager {
    /// 快速檢查志工聯絡權限
    func checkVolunteerContactPermission(for disasterRequestId: UUID) -> (canView: Bool, canContact: Bool) {
        let canView = canViewVolunteerContacts(for: disasterRequestId)
        let canContact = canContactVolunteer(volunteerId: UUID(), for: disasterRequestId) // volunteerId 在實際使用時會傳入

        return (canView: canView, canContact: canContact)
    }

    /// 為特定災害要求請求志工聯絡權限
    func requestVolunteerContactPermission(
        for disasterRequestId: UUID,
        reason: String = "需要聯絡志工協助救災"
    ) -> AnyPublisher<PermissionRequest, NetworkError> {
        return requestPermission(
            type: .viewVolunteerContacts,
            targetResourceId: disasterRequestId.uuidString,
            reason: reason
        )
    }
}