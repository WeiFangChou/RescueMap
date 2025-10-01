//
//  PushNotificationService.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import Combine
import UIKit

// MARK: - Push Notification Service
class PushNotificationService: ObservableObject {
    static let shared = PushNotificationService()

    @Published var deviceToken: String?
    @Published var isRegisteredForRemoteNotifications = false

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization
    private init() {
        setupObservers()
    }

    // MARK: - Remote Notification Registration

    /// 註冊遠端推播通知
    func registerForRemoteNotifications() {
        guard NotificationManager.shared.isNotificationEnabled else {
            debugPrint("❌ 本地通知未授權，無法註冊遠端推播")
            return
        }

        DispatchQueue.main.async {
            UIApplication.shared.registerForRemoteNotifications()
            debugPrint("📱 開始註冊遠端推播通知")
        }
    }

    /// 處理設備 Token 註冊成功
    func didRegisterForRemoteNotifications(withDeviceToken deviceToken: Data) {
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        self.deviceToken = tokenString
        self.isRegisteredForRemoteNotifications = true

        debugPrint("✅ 遠端推播 Token 註冊成功: \(tokenString)")

        // 將 Token 上傳到伺服器
        uploadDeviceToken(tokenString)
    }

    /// 處理設備 Token 註冊失敗
    func didFailToRegisterForRemoteNotifications(withError error: Error) {
        self.isRegisteredForRemoteNotifications = false
        debugPrint("❌ 遠端推播 Token 註冊失敗: \(error.localizedDescription)")
    }

    /// 處理接收到遠端推播通知
    func didReceiveRemoteNotification(userInfo: [AnyHashable: Any]) {
        debugPrint("📨 收到遠端推播通知: \(userInfo)")

        // 解析推播內容
        if let notificationData = parseRemoteNotification(userInfo) {
            handleRemoteNotification(notificationData)
        }
    }

    // MARK: - Server Communication

    /// 上傳設備 Token 到伺服器
    private func uploadDeviceToken(_ token: String) {
        guard let deviceId = DeviceManager.shared.deviceId else {
            debugPrint("❌ 設備ID不存在，無法上傳推播 Token")
            return
        }

        let parameters: [String: Any] = [
            "deviceId": deviceId,
            "pushToken": token,
            "platform": "iOS",
            "appVersion": APIConstants.DeviceInfo.appVersion,
            "osVersion": APIConstants.DeviceInfo.osVersion
        ]

        NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.deviceRegister,
            parameters: parameters,
            responseType: PushTokenResponse.self
        )
        .sink(
            receiveCompletion: { completion in
                if case .failure(let error) = completion {
                    debugPrint("❌ 推播 Token 上傳失敗: \(error.localizedDescription)")
                }
            },
            receiveValue: { response in
                debugPrint("✅ 推播 Token 上傳成功: \(response.message ?? "無訊息")")
            }
        )
        .store(in: &cancellables)
    }

    /// 向伺服器請求發送推播通知
    func requestPushNotification(for request: DisasterRequest, type: PushNotificationType) -> AnyPublisher<EmptyResponse, NetworkError> {
        let parameters: [String: Any] = [
            "requestId": request.id.uuidString,
            "type": type.rawValue,
            "priority": request.priority.rawValue,
            "title": request.title,
            "location": request.location.city,
            "targetAudience": type.targetAudience
        ]

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.sendPushNotification,
            parameters: parameters,
            responseType: EmptyResponse.self
        )
    }

    // MARK: - Notification Parsing and Handling

    private func parseRemoteNotification(_ userInfo: [AnyHashable: Any]) -> RemoteNotificationData? {
        // 解析 APNs 格式
        guard let aps = userInfo["aps"] as? [String: Any] else {
            debugPrint("❌ 無效的推播格式：缺少 aps")
            return nil
        }

        var title = ""
        var body = ""

        if let alert = aps["alert"] as? [String: Any] {
            title = alert["title"] as? String ?? ""
            body = alert["body"] as? String ?? ""
        } else if let alertString = aps["alert"] as? String {
            body = alertString
        }

        let badge = aps["badge"] as? Int
        let sound = aps["sound"] as? String

        // 解析自定義數據
        let type = userInfo["type"] as? String
        let requestId = userInfo["requestId"] as? String
        let priority = userInfo["priority"] as? String

        return RemoteNotificationData(
            title: title,
            body: body,
            badge: badge,
            sound: sound,
            type: type,
            requestId: requestId,
            priority: priority,
            customData: userInfo
        )
    }

    private func handleRemoteNotification(_ notification: RemoteNotificationData) {
        // 更新角標
        if let badge = notification.badge {
            NotificationManager.shared.updateBadgeCount(badge)
        }

        // 根據通知類型處理
        guard let typeString = notification.type,
              let notificationType = RemoteNotificationType(rawValue: typeString) else {
            debugPrint("❌ 未知的遠端通知類型")
            return
        }

        switch notificationType {
        case .newDisasterRequest:
            handleNewDisasterRequestNotification(notification)

        case .volunteerResponse:
            handleVolunteerResponseNotification(notification)

        case .statusUpdate:
            handleStatusUpdateNotification(notification)

        case .emergencyAlert:
            handleEmergencyAlertNotification(notification)

        case .volunteerMatch:
            handleVolunteerMatchNotification(notification)

        case .systemAnnouncement:
            handleSystemAnnouncementNotification(notification)
        }

        // 同步最新數據
        syncDataAfterNotification()
    }

    private func handleNewDisasterRequestNotification(_ notification: RemoteNotificationData) {
        debugPrint("🆘 新救災要求推播通知")

        // 刷新救災要求列表
        DisasterRequestManager.shared.fetchAllRequests()
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { _ in
                    debugPrint("✅ 救災要求列表已更新")
                }
            )
            .store(in: &cancellables)
    }

    private func handleVolunteerResponseNotification(_ notification: RemoteNotificationData) {
        debugPrint("🙋 志工回應推播通知")

        // 刷新我的要求
        DisasterRequestManager.shared.fetchMyRequests()
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { _ in
                    debugPrint("✅ 我的要求列表已更新")
                }
            )
            .store(in: &cancellables)
    }

    private func handleStatusUpdateNotification(_ notification: RemoteNotificationData) {
        debugPrint("📊 狀態更新推播通知")

        // 刷新特定要求
        if let requestId = notification.requestId {
            refreshSpecificRequest(requestId: requestId)
        }
    }

    private func handleEmergencyAlertNotification(_ notification: RemoteNotificationData) {
        debugPrint("🚨 緊急警報推播通知")

        // 立即同步所有數據
        DisasterRequestManager.shared.syncData()

        // 顯示緊急警報 UI
        showEmergencyAlert(notification)
    }

    private func handleVolunteerMatchNotification(_ notification: RemoteNotificationData) {
        debugPrint("🤝 志工媒合推播通知")

        // 刷新匹配數據
        if let requestId = notification.requestId {
            refreshVolunteerMatches(requestId: requestId)
        }
    }

    private func handleSystemAnnouncementNotification(_ notification: RemoteNotificationData) {
        debugPrint("📢 系統公告推播通知")

        // 顯示系統公告
        showSystemAnnouncement(notification)
    }

    // MARK: - Helper Methods

    private func refreshSpecificRequest(requestId: String) {
        // 在實際應用中，這裡會調用特定要求的 API
        debugPrint("🔄 刷新特定要求: \(requestId)")
    }

    private func refreshVolunteerMatches(requestId: String) {
        // 刷新志工媒合數據
        debugPrint("🔄 刷新志工媒合: \(requestId)")
    }

    private func showEmergencyAlert(_ notification: RemoteNotificationData) {
        // 在 UI 中顯示緊急警報
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .showEmergencyAlert,
                object: nil,
                userInfo: notification.customData
            )
        }
    }

    private func showSystemAnnouncement(_ notification: RemoteNotificationData) {
        // 在 UI 中顯示系統公告
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .showSystemAnnouncement,
                object: nil,
                userInfo: notification.customData
            )
        }
    }

    private func syncDataAfterNotification() {
        // 延遲一段時間後同步數據，避免過於頻繁的 API 調用
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            DisasterRequestManager.shared.syncData()
        }
    }

    private func setupObservers() {
        // 監聽應用程式狀態變化
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                self?.checkRegistrationStatus()
            }
            .store(in: &cancellables)

        // 監聽本地通知權限變化
        NotificationManager.shared.$isNotificationEnabled
            .sink { [weak self] isEnabled in
                if isEnabled && self?.deviceToken == nil {
                    self?.registerForRemoteNotifications()
                }
            }
            .store(in: &cancellables)
    }

    private func checkRegistrationStatus() {
        // 檢查推播註冊狀態
        let isRegistered = UIApplication.shared.isRegisteredForRemoteNotifications
        if isRegistered != isRegisteredForRemoteNotifications {
            isRegisteredForRemoteNotifications = isRegistered
            debugPrint("📱 遠端推播註冊狀態: \(isRegistered)")
        }
    }
}

// MARK: - Data Models

struct RemoteNotificationData {
    let title: String
    let body: String
    let badge: Int?
    let sound: String?
    let type: String?
    let requestId: String?
    let priority: String?
    let customData: [AnyHashable: Any]
}

struct PushTokenResponse: Codable {
    let success: Bool
    let message: String?
    let tokenId: String?
}

// MARK: - Notification Types

enum RemoteNotificationType: String, CaseIterable {
    case newDisasterRequest = "new_disaster_request"
    case volunteerResponse = "volunteer_response"
    case statusUpdate = "status_update"
    case emergencyAlert = "emergency_alert"
    case volunteerMatch = "volunteer_match"
    case systemAnnouncement = "system_announcement"
}

enum PushNotificationType: String, CaseIterable {
    case broadcastRequest = "broadcast_request"
    case notifyVolunteers = "notify_volunteers"
    case emergencyAlert = "emergency_alert"
    case statusUpdate = "status_update"

    var targetAudience: String {
        switch self {
        case .broadcastRequest:
            return "all_users"
        case .notifyVolunteers:
            return "matching_volunteers"
        case .emergencyAlert:
            return "nearby_users"
        case .statusUpdate:
            return "request_followers"
        }
    }
}

// MARK: - API Extensions

extension APIConstants.Endpoints {
    static let sendPushNotification = "\(APIConstants.Environment.current)/api/notifications/push"
    static let updatePushToken = "\(APIConstants.Environment.current)/api/device/push-token"
}

// MARK: - Notification Center Extensions

extension Notification.Name {
    static let showEmergencyAlert = Notification.Name("showEmergencyAlert")
    static let showSystemAnnouncement = Notification.Name("showSystemAnnouncement")
    static let pushNotificationReceived = Notification.Name("pushNotificationReceived")
}