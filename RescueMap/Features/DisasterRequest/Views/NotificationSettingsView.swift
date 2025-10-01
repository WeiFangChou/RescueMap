//
//  NotificationSettingsView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import Combine

struct NotificationSettingsView: View {
    @StateObject private var notificationManager = NotificationManager.shared
    @StateObject private var pushService = PushNotificationService.shared
    @State private var showingPermissionAlert = false

    var body: some View {
        NavigationStack {
            List {
                // Permission Status Section
                Section {
                    PermissionStatusCard()
                }

                // Notification Types Section
                Section("通知類型") {
                    NotificationTypeToggle(
                        title: "新救災要求",
                        description: "當附近有新的救災要求時通知我",
                        icon: "exclamationmark.triangle.fill",
                        isEnabled: .constant(true) // 預設開啟，實際應該是從用戶設定讀取
                    )

                    NotificationTypeToggle(
                        title: "志工回應",
                        description: "當有志工回應我的要求時通知我",
                        icon: "person.2.fill",
                        isEnabled: .constant(true)
                    )

                    NotificationTypeToggle(
                        title: "緊急警報",
                        description: "接收緊急救災警報通知",
                        icon: "siren",
                        isEnabled: .constant(true)
                    )

                    NotificationTypeToggle(
                        title: "狀態更新",
                        description: "救災要求狀態變更時通知我",
                        icon: "arrow.clockwise",
                        isEnabled: .constant(true)
                    )

                    NotificationTypeToggle(
                        title: "志工媒合",
                        description: "找到合適志工時通知我",
                        icon: "person.crop.circle.badge.checkmark",
                        isEnabled: .constant(true)
                    )
                }

                // Emergency Settings Section
                Section("緊急設定") {
                    HStack {
                        Image(systemName: "bell.badge.fill")
                            .foregroundColor(.red)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("緊急通知")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            Text("即使在勿擾模式下也接收緊急通知")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: .constant(true))
                            .labelsHidden()
                    }
                }

                // Quiet Hours Section
                Section("安靜時段") {
                    HStack {
                        Image(systemName: "moon.fill")
                            .foregroundColor(.purple)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("夜間勿擾")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            Text("晚上 22:00 至早上 08:00 暫停非緊急通知")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: .constant(false))
                            .labelsHidden()
                    }
                }

                // Test Notification Section
                Section("測試") {
                    Button {
                        sendTestNotification()
                    } label: {
                        HStack {
                            Image(systemName: "bell.and.waves.left.and.right")
                                .foregroundColor(.blue)
                                .frame(width: 24)

                            Text("發送測試通知")
                                .foregroundColor(.primary)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .disabled(!notificationManager.isNotificationEnabled)
                }

                // Device Information Section
                Section("設備資訊") {
                    DeviceInfoRow(
                        title: "本地通知",
                        value: notificationManager.isNotificationEnabled ? "已啟用" : "未啟用",
                        color: notificationManager.isNotificationEnabled ? .green : .red
                    )

                    DeviceInfoRow(
                        title: "遠端推播",
                        value: pushService.isRegisteredForRemoteNotifications ? "已註冊" : "未註冊",
                        color: pushService.isRegisteredForRemoteNotifications ? .green : .orange
                    )

                    if let deviceToken = pushService.deviceToken {
                        DeviceInfoRow(
                            title: "推播 Token",
                            value: "\(deviceToken.prefix(12))...",
                            color: .blue
                        )
                    }
                }
            }
            .navigationTitle("通知設定")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                checkNotificationStatus()
            }
            .alert("需要通知權限", isPresented: $showingPermissionAlert) {
                Button("前往設定") {
                    notificationManager.openNotificationSettings()
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("請在系統設定中開啟通知權限，以接收救災相關的重要通知。")
            }
        }
    }

    private func checkNotificationStatus() {
        notificationManager.checkAuthorizationStatus()
    }

    private func sendTestNotification() {
        guard notificationManager.isNotificationEnabled else {
            showingPermissionAlert = true
            return
        }

        // 創建測試救災要求
        let testRequest = DisasterRequest(
            title: "測試通知",
            description: "這是一個測試通知，用於驗證推播功能是否正常運作。",
            priority: .normal,
            location: RequestLocation(
                coordinate: LocationCoordinate(latitude: 25.0330, longitude: 121.5654),
                address: "測試地址",
                city: "台北市"
            ),
            requiredSkills: ["medical"],
            contactMethod: .app,
            creatorDeviceId: DeviceManager.shared.deviceId ?? "test"
        )

        notificationManager.sendDisasterRequestNotification(request: testRequest)
        debugPrint("🔔 測試通知已發送")
    }
}

// MARK: - Permission Status Card
struct PermissionStatusCard: View {
    @StateObject private var notificationManager = NotificationManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: statusIcon)
                    .foregroundColor(statusColor)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle)
                        .font(.headline)
                        .fontWeight(.medium)

                    Text(statusDescription)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            if !notificationManager.isNotificationEnabled {
                Button {
                    requestPermission()
                } label: {
                    Text("開啟通知")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.blue)
                        .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(statusColor.opacity(0.1))
        .cornerRadius(12)
    }

    private var statusIcon: String {
        switch notificationManager.authorizationStatus {
        case .authorized, .provisional:
            return "checkmark.circle.fill"
        case .denied:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        case .ephemeral:
            return "clock.circle.fill"
        @unknown default:
            return "exclamationmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch notificationManager.authorizationStatus {
        case .authorized, .provisional:
            return .green
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        case .ephemeral:
            return .blue
        @unknown default:
            return .gray
        }
    }

    private var statusTitle: String {
        switch notificationManager.authorizationStatus {
        case .authorized:
            return "通知已啟用"
        case .provisional:
            return "安靜通知已啟用"
        case .denied:
            return "通知已被拒絕"
        case .notDetermined:
            return "尚未設定通知權限"
        case .ephemeral:
            return "臨時通知權限"
        @unknown default:
            return "未知狀態"
        }
    }

    private var statusDescription: String {
        switch notificationManager.authorizationStatus {
        case .authorized:
            return "您將接收所有救災相關通知"
        case .provisional:
            return "您將安靜地接收通知"
        case .denied:
            return "請在系統設定中開啟通知權限"
        case .notDetermined:
            return "點擊下方按鈕開啟通知權限"
        case .ephemeral:
            return "僅限本次使用的通知權限"
        @unknown default:
            return "無法確定通知權限狀態"
        }
    }

    private func requestPermission() {
        notificationManager.requestAuthorization()
            .sink { granted in
                if granted {
                    PushNotificationService.shared.registerForRemoteNotifications()
                }
            }
            .store(in: &notificationManager.cancellables)
    }
}

// MARK: - Notification Type Toggle
struct NotificationTypeToggle: View {
    let title: String
    let description: String
    let icon: String
    @Binding var isEnabled: Bool

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Toggle("", isOn: $isEnabled)
                .labelsHidden()
        }
    }
}

// MARK: - Device Info Row
struct DeviceInfoRow: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(color)
        }
    }
}

#Preview {
    NotificationSettingsView()
}
