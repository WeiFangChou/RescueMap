//
//  NotificationManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import UserNotifications
import Combine
import UIKit

// MARK: - Notification Manager
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()

    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published var isNotificationEnabled = false

    private let userNotificationCenter = UNUserNotificationCenter.current()
    var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization
    override private init() {
        super.init()
        userNotificationCenter.delegate = self
        checkAuthorizationStatus()
        setupNotificationCategories()
    }

    deinit {
        cancellables.removeAll()
        userNotificationCenter.delegate = nil
    }

    // MARK: - Authorization

    /// 請求推播通知權限
    func requestAuthorization() -> AnyPublisher<Bool, Never> {
        Future { [weak self] promise in
            self?.userNotificationCenter.requestAuthorization(options: [.alert, .badge, .sound, .provisional]) { granted, error in
                DispatchQueue.main.async {
                    if let error = error {
                        debugPrint("❌ 推播權限請求失敗: \(error.localizedDescription)")
                        promise(.success(false))
                    } else {
                        debugPrint(granted ? "✅ 推播權限已授予" : "❌ 推播權限被拒絕")
                        self?.checkAuthorizationStatus()
                        promise(.success(granted))
                    }
                }
            }
        }
        .eraseToAnyPublisher()
    }

    /// 檢查當前授權狀態
    func checkAuthorizationStatus() {
        userNotificationCenter.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.authorizationStatus = settings.authorizationStatus
                self?.isNotificationEnabled = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
                debugPrint("📱 推播權限狀態: \(settings.authorizationStatus.rawValue)")
            }
        }
    }

    /// 開啟系統設定頁面
    func openNotificationSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }

        if UIApplication.shared.canOpenURL(settingsURL) {
            UIApplication.shared.open(settingsURL)
        }
    }

    // MARK: - Local Notifications

    /// 發送災害要求通知
    func sendDisasterRequestNotification(request: DisasterRequest) {
        guard isNotificationEnabled else { return }

        let content = createDisasterRequestContent(request: request)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let notificationRequest = UNNotificationRequest(
            identifier: "disaster_request_\(request.id.uuidString)",
            content: content,
            trigger: trigger
        )

        scheduleNotification(notificationRequest)
    }

    /// 發送志工回應通知
    func sendVolunteerResponseNotification(volunteerName: String, requestTitle: String, requestId: UUID) {
        guard isNotificationEnabled else { return }

        let content = createVolunteerResponseContent(
            volunteerName: volunteerName,
            requestTitle: requestTitle,
            requestId: requestId
        )
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let notificationRequest = UNNotificationRequest(
            identifier: "volunteer_response_\(requestId.uuidString)_\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )

        scheduleNotification(notificationRequest)
    }

    /// 發送狀態更新通知
    func sendStatusUpdateNotification(request: DisasterRequest, newStatus: RequestStatus) {
        guard isNotificationEnabled else { return }

        let content = createStatusUpdateContent(request: request, newStatus: newStatus)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let notificationRequest = UNNotificationRequest(
            identifier: "status_update_\(request.id.uuidString)",
            content: content,
            trigger: trigger
        )

        scheduleNotification(notificationRequest)
    }

    /// 發送緊急救災通知
    func sendEmergencyAlertNotification(request: DisasterRequest) {
        guard isNotificationEnabled else { return }

        let content = createEmergencyAlertContent(request: request)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let notificationRequest = UNNotificationRequest(
            identifier: "emergency_alert_\(request.id.uuidString)",
            content: content,
            trigger: trigger
        )

        scheduleNotification(notificationRequest)
    }

    /// 發送志工媒合通知
    func sendVolunteerMatchNotification(matchedVolunteers: Int, requestTitle: String, requestId: UUID) {
        guard isNotificationEnabled else { return }

        let content = createVolunteerMatchContent(
            matchedVolunteers: matchedVolunteers,
            requestTitle: requestTitle,
            requestId: requestId
        )
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)

        let notificationRequest = UNNotificationRequest(
            identifier: "volunteer_match_\(requestId.uuidString)",
            content: content,
            trigger: trigger
        )

        scheduleNotification(notificationRequest)
    }

    // MARK: - Scheduled Notifications

    /// 發送定時提醒通知
    func scheduleReminderNotification(for request: DisasterRequest, at date: Date) {
        guard isNotificationEnabled else { return }

        let content = createReminderContent(request: request)
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date),
            repeats: false
        )

        let notificationRequest = UNNotificationRequest(
            identifier: "reminder_\(request.id.uuidString)",
            content: content,
            trigger: trigger
        )

        scheduleNotification(notificationRequest)
    }

    /// 取消特定通知
    func cancelNotification(identifier: String) {
        userNotificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
        userNotificationCenter.removeDeliveredNotifications(withIdentifiers: [identifier])
        debugPrint("🔕 取消通知: \(identifier)")
    }

    /// 取消所有通知
    func cancelAllNotifications() {
        userNotificationCenter.removeAllPendingNotificationRequests()
        userNotificationCenter.removeAllDeliveredNotifications()
        debugPrint("🔕 取消所有通知")
    }

    // MARK: - Notification Badge

    /// 更新應用程式角標
    func updateBadgeCount(_ count: Int) {
        DispatchQueue.main.async {
            UIApplication.shared.applicationIconBadgeNumber = count
        }
    }

    /// 清除角標
    func clearBadge() {
        updateBadgeCount(0)
    }

    // MARK: - Private Methods

    private func scheduleNotification(_ request: UNNotificationRequest) {
        userNotificationCenter.add(request) { error in
            if let error = error {
                debugPrint("❌ 推播通知發送失敗: \(error.localizedDescription)")
            } else {
                debugPrint("📨 推播通知已排程: \(request.identifier)")
            }
        }
    }

    private func createDisasterRequestContent(request: DisasterRequest) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "新的救災要求"
        content.body = "\(request.priority.rawValue)：\(request.title) - \(request.location.city)"
        content.sound = request.priority == .emergency ? .defaultCritical : .default
        content.badge = NSNumber(value: UIApplication.shared.applicationIconBadgeNumber + 1)
        content.categoryIdentifier = NotificationCategory.disasterRequest.rawValue
        content.userInfo = [
            "type": NotificationType.disasterRequest.rawValue,
            "requestId": request.id.uuidString,
            "priority": request.priority.rawValue
        ]

        return content
    }

    private func createVolunteerResponseContent(volunteerName: String, requestTitle: String, requestId: UUID) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "有志工回應了您的救災要求"
        content.body = "\(volunteerName) 願意協助「\(requestTitle)」"
        content.sound = .default
        content.badge = NSNumber(value: UIApplication.shared.applicationIconBadgeNumber + 1)
        content.categoryIdentifier = NotificationCategory.volunteerResponse.rawValue
        content.userInfo = [
            "type": NotificationType.volunteerResponse.rawValue,
            "requestId": requestId.uuidString,
            "volunteerName": volunteerName
        ]

        return content
    }

    private func createStatusUpdateContent(request: DisasterRequest, newStatus: RequestStatus) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "救災要求狀態更新"
        content.body = "「\(request.title)」狀態已更新為：\(newStatus.rawValue)"
        content.sound = .default
        content.badge = NSNumber(value: UIApplication.shared.applicationIconBadgeNumber + 1)
        content.categoryIdentifier = NotificationCategory.statusUpdate.rawValue
        content.userInfo = [
            "type": NotificationType.statusUpdate.rawValue,
            "requestId": request.id.uuidString,
            "newStatus": newStatus.rawValue
        ]

        return content
    }

    private func createEmergencyAlertContent(request: DisasterRequest) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "🚨 緊急救災警報"
        content.body = "緊急要求：\(request.title) - \(request.location.displayAddress)"
        content.sound = .defaultCritical
        content.badge = NSNumber(value: UIApplication.shared.applicationIconBadgeNumber + 1)
        content.categoryIdentifier = NotificationCategory.emergencyAlert.rawValue
        content.userInfo = [
            "type": NotificationType.emergencyAlert.rawValue,
            "requestId": request.id.uuidString,
            "priority": RequestPriority.emergency.rawValue
        ]

        return content
    }

    private func createVolunteerMatchContent(matchedVolunteers: Int, requestTitle: String, requestId: UUID) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "找到合適的志工了"
        content.body = "為「\(requestTitle)」找到了 \(matchedVolunteers) 位合適的志工"
        content.sound = .default
        content.badge = NSNumber(value: UIApplication.shared.applicationIconBadgeNumber + 1)
        content.categoryIdentifier = NotificationCategory.volunteerMatch.rawValue
        content.userInfo = [
            "type": NotificationType.volunteerMatch.rawValue,
            "requestId": requestId.uuidString,
            "matchedCount": matchedVolunteers
        ]

        return content
    }

    private func createReminderContent(request: DisasterRequest) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "救災要求提醒"
        content.body = "別忘了追蹤「\(request.title)」的進度"
        content.sound = .default
        content.badge = NSNumber(value: UIApplication.shared.applicationIconBadgeNumber + 1)
        content.categoryIdentifier = NotificationCategory.reminder.rawValue
        content.userInfo = [
            "type": NotificationType.reminder.rawValue,
            "requestId": request.id.uuidString
        ]

        return content
    }

    private func setupNotificationCategories() {
        // 災害要求分類
        let disasterRequestCategory = UNNotificationCategory(
            identifier: NotificationCategory.disasterRequest.rawValue,
            actions: [
                UNNotificationAction(identifier: "VIEW_REQUEST", title: "查看詳情", options: [.foreground]),
                UNNotificationAction(identifier: "VOLUNTEER", title: "我要協助", options: [.foreground])
            ],
            intentIdentifiers: [],
            options: []
        )

        // 志工回應分類
        let volunteerResponseCategory = UNNotificationCategory(
            identifier: NotificationCategory.volunteerResponse.rawValue,
            actions: [
                UNNotificationAction(identifier: "VIEW_VOLUNTEER", title: "查看志工", options: [.foreground]),
                UNNotificationAction(identifier: "CONTACT_VOLUNTEER", title: "聯絡志工", options: [.foreground])
            ],
            intentIdentifiers: [],
            options: []
        )

        // 緊急警報分類
        let emergencyAlertCategory = UNNotificationCategory(
            identifier: NotificationCategory.emergencyAlert.rawValue,
            actions: [
                UNNotificationAction(identifier: "EMERGENCY_RESPOND", title: "立即回應", options: [.foreground]),
                UNNotificationAction(identifier: "VIEW_EMERGENCY", title: "查看詳情", options: [.foreground])
            ],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )

        // 狀態更新分類
        let statusUpdateCategory = UNNotificationCategory(
            identifier: NotificationCategory.statusUpdate.rawValue,
            actions: [
                UNNotificationAction(identifier: "VIEW_STATUS", title: "查看狀態", options: [.foreground])
            ],
            intentIdentifiers: [],
            options: []
        )

        // 志工媒合分類
        let volunteerMatchCategory = UNNotificationCategory(
            identifier: NotificationCategory.volunteerMatch.rawValue,
            actions: [
                UNNotificationAction(identifier: "VIEW_MATCHES", title: "查看媒合", options: [.foreground])
            ],
            intentIdentifiers: [],
            options: []
        )

        // 提醒分類
        let reminderCategory = UNNotificationCategory(
            identifier: NotificationCategory.reminder.rawValue,
            actions: [
                UNNotificationAction(identifier: "VIEW_REMINDER", title: "查看要求", options: [.foreground]),
                UNNotificationAction(identifier: "SNOOZE", title: "稍後提醒", options: [])
            ],
            intentIdentifiers: [],
            options: []
        )

        userNotificationCenter.setNotificationCategories([
            disasterRequestCategory,
            volunteerResponseCategory,
            emergencyAlertCategory,
            statusUpdateCategory,
            volunteerMatchCategory,
            reminderCategory
        ])

        debugPrint("📱 推播通知分類已設置")
    }
}

// MARK: - UNUserNotificationCenterDelegate
extension NotificationManager: UNUserNotificationCenterDelegate {

    /// 應用程式在前景時收到通知
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        debugPrint("📨 前景通知: \(notification.request.content.title)")

        // 在前景時也顯示通知
        completionHandler([.banner, .sound, .badge])
    }

    /// 用戶點擊通知
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let actionIdentifier = response.actionIdentifier

        debugPrint("📱 通知回應: \(actionIdentifier)")
        debugPrint("📱 通知內容: \(userInfo)")

        handleNotificationResponse(actionIdentifier: actionIdentifier, userInfo: userInfo)

        completionHandler()
    }

    private func handleNotificationResponse(actionIdentifier: String, userInfo: [AnyHashable: Any]) {
        guard let typeString = userInfo["type"] as? String,
              let notificationType = NotificationType(rawValue: typeString) else {
            debugPrint("❌ 無法解析通知類型")
            return
        }

        switch actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            // 點擊通知本體
            handleDefaultAction(type: notificationType, userInfo: userInfo)

        case "VIEW_REQUEST", "VIEW_EMERGENCY", "VIEW_STATUS", "VIEW_REMINDER":
            // 查看要求詳情
            if let requestId = userInfo["requestId"] as? String {
                navigateToRequestDetail(requestId: requestId)
            }

        case "VOLUNTEER", "EMERGENCY_RESPOND":
            // 我要協助
            if let requestId = userInfo["requestId"] as? String {
                navigateToVolunteerResponse(requestId: requestId)
            }

        case "VIEW_VOLUNTEER", "CONTACT_VOLUNTEER":
            // 查看/聯絡志工
            if let requestId = userInfo["requestId"] as? String {
                navigateToVolunteerContact(requestId: requestId)
            }

        case "VIEW_MATCHES":
            // 查看媒合
            if let requestId = userInfo["requestId"] as? String {
                navigateToVolunteerMatches(requestId: requestId)
            }

        case "SNOOZE":
            // 稍後提醒
            if let requestId = userInfo["requestId"] as? String {
                scheduleSnoozeReminder(requestId: requestId)
            }

        default:
            debugPrint("❓ 未知的通知動作: \(actionIdentifier)")
        }
    }

    private func handleDefaultAction(type: NotificationType, userInfo: [AnyHashable: Any]) {
        switch type {
        case .disasterRequest, .emergencyAlert:
            if let requestId = userInfo["requestId"] as? String {
                navigateToRequestDetail(requestId: requestId)
            }

        case .volunteerResponse:
            if let requestId = userInfo["requestId"] as? String {
                navigateToMyRequestDetail(requestId: requestId)
            }

        case .statusUpdate, .reminder:
            if let requestId = userInfo["requestId"] as? String {
                navigateToRequestDetail(requestId: requestId)
            }

        case .volunteerMatch:
            if let requestId = userInfo["requestId"] as? String {
                navigateToVolunteerMatches(requestId: requestId)
            }
        }
    }

    // MARK: - Navigation Helpers

    private func navigateToRequestDetail(requestId: String) {
        NotificationCenter.default.post(
            name: .navigateToRequestDetail,
            object: nil,
            userInfo: ["requestId": requestId]
        )
    }

    private func navigateToMyRequestDetail(requestId: String) {
        NotificationCenter.default.post(
            name: .navigateToMyRequestDetail,
            object: nil,
            userInfo: ["requestId": requestId]
        )
    }

    private func navigateToVolunteerResponse(requestId: String) {
        NotificationCenter.default.post(
            name: .navigateToVolunteerResponse,
            object: nil,
            userInfo: ["requestId": requestId]
        )
    }

    private func navigateToVolunteerContact(requestId: String) {
        NotificationCenter.default.post(
            name: .navigateToVolunteerContact,
            object: nil,
            userInfo: ["requestId": requestId]
        )
    }

    private func navigateToVolunteerMatches(requestId: String) {
        NotificationCenter.default.post(
            name: .navigateToVolunteerMatches,
            object: nil,
            userInfo: ["requestId": requestId]
        )
    }

    private func scheduleSnoozeReminder(requestId: String) {
        // 1小時後再次提醒
        if let request = DisasterRequestManager.shared.disasterRequests.first(where: { $0.id.uuidString == requestId }) {
            let snoozeDate = Date().addingTimeInterval(3600) // 1 hour
            scheduleReminderNotification(for: request, at: snoozeDate)
            debugPrint("⏰ 已設置稍後提醒: \(requestId)")
        }
    }
}

// MARK: - Notification Types and Categories
enum NotificationType: String, CaseIterable {
    case disasterRequest = "disaster_request"
    case volunteerResponse = "volunteer_response"
    case statusUpdate = "status_update"
    case emergencyAlert = "emergency_alert"
    case volunteerMatch = "volunteer_match"
    case reminder = "reminder"
}

enum NotificationCategory: String, CaseIterable {
    case disasterRequest = "DISASTER_REQUEST"
    case volunteerResponse = "VOLUNTEER_RESPONSE"
    case statusUpdate = "STATUS_UPDATE"
    case emergencyAlert = "EMERGENCY_ALERT"
    case volunteerMatch = "VOLUNTEER_MATCH"
    case reminder = "REMINDER"
}

// MARK: - Notification Navigation Extensions
extension Notification.Name {
    static let navigateToRequestDetail = Notification.Name("navigateToRequestDetail")
    static let navigateToMyRequestDetail = Notification.Name("navigateToMyRequestDetail")
    static let navigateToVolunteerResponse = Notification.Name("navigateToVolunteerResponse")
    static let navigateToVolunteerContact = Notification.Name("navigateToVolunteerContact")
    static let navigateToVolunteerMatches = Notification.Name("navigateToVolunteerMatches")
}
