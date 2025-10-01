//
//  RescueMapApp.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import SwiftData
import Combine

@main
struct RescueMapApp: App {

    init() {
        // 應用啟動時自動註冊設備
        DeviceManager.shared.autoRegisterIfNeeded()

        // 初始化 API 資料載入
        initializeAPIData()

        // 設置推播通知
        setupNotifications()
    }

    private func initializeAPIData() {
        // 延遲初始化以確保應用完全載入
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            // 同步災害要求資料
            DisasterRequestManager.shared.syncData()

            // 同步志工資料
            VolunteerManager.shared.loadVolunteers()

            debugPrint("🚀 API 資料初始化完成")
        }
    }

    private func setupNotifications() {
        // 請求本地通知權限
        NotificationManager.shared.requestAuthorization()
            .sink { granted in
                if granted {
                    // 註冊遠端推播通知
                    PushNotificationService.shared.registerForRemoteNotifications()
                }
            }
            .store(in: &NotificationManager.shared.cancellables)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
