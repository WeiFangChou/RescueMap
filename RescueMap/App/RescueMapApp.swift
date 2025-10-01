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

        // 設置推播通知
        setupNotifications()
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
