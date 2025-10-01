//
//  DeviceManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import UIKit
import Combine
import CryptoKit

// MARK: - Device Manager
class DeviceManager: ObservableObject {
    static let shared = DeviceManager()

    @Published var isDeviceRegistered = false
    @Published var registrationStatus: RegistrationStatus = .notRegistered

    private(set) var deviceId: String?
    private(set) var deviceInfo: DeviceInfo?

    private let userDefaults = UserDefaults.standard
    private let deviceIdKey = "DEVICE_ID"
    private let deviceInfoKey = "DEVICE_INFO"
    private let registrationStatusKey = "REGISTRATION_STATUS"

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization
    private init() {
        loadDeviceInfo()
        setupObservers()
    }

    deinit {
        cancellables.removeAll()
    }

    // MARK: - Public Methods

    /// 獲取或創建設備ID
    func getOrCreateDeviceId() -> String {
        if let existingDeviceId = deviceId {
            return existingDeviceId
        }

        // 優先從 Keychain 讀取
        if let keychainDeviceId = KeychainManager.shared.loadDeviceId() {
            self.deviceId = keychainDeviceId
            debugPrint("🔐 從 Keychain 載入設備ID: \(keychainDeviceId)")
            return keychainDeviceId
        }

        // 嘗試從 UserDefaults 讀取並遷移到 Keychain
        if let savedDeviceId = userDefaults.string(forKey: deviceIdKey) {
            self.deviceId = savedDeviceId
            try? KeychainManager.shared.saveDeviceId(savedDeviceId)
            userDefaults.removeObject(forKey: deviceIdKey)
            debugPrint("📱 遷移設備ID到 Keychain: \(savedDeviceId)")
            return savedDeviceId
        }

        // 創建新的安全 Device ID
        let newDeviceId = generateSecureDeviceId()
        self.deviceId = newDeviceId
        try? KeychainManager.shared.saveDeviceId(newDeviceId)
        debugPrint("🔐 生成安全的設備ID: \(newDeviceId)")

        return newDeviceId
    }

    /// 生成安全的設備ID
    private func generateSecureDeviceId() -> String {
        // 使用多個設備特徵產生唯一ID
        let vendorId = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        let deviceName = UIDevice.current.name
        let systemVersion = UIDevice.current.systemVersion
        let timestamp = String(Int(Date().timeIntervalSince1970))

        // 組合所有特徵
        let combinedString = "\(vendorId)_\(deviceName)_\(systemVersion)_\(timestamp)"

        // 使用 SHA256 雜湊產生固定長度的ID
        let data = Data(combinedString.utf8)
        let hash = SHA256.hash(data: data)
        let hashString = hash.compactMap { String(format: "%02x", $0) }.joined()

        // 返回前32位作為 Device ID
        return "iOS_" + hashString.prefix(32)
    }

    /// 註冊設備到伺服器
    func registerDevice() -> AnyPublisher<DeviceRegistrationResponse, NetworkError> {
        guard let deviceId = deviceId else {
            return Fail(error: NetworkError.invalidRequestData)
                .eraseToAnyPublisher()
        }

        registrationStatus = .registering

        let parameters: [String: Any] = [
            APIConstants.Parameters.DeviceRegistration.deviceId: deviceId,
            APIConstants.Parameters.DeviceRegistration.deviceInfo: collectDeviceInfo().toDictionary(),
            APIConstants.Parameters.DeviceRegistration.appVersion: APIConstants.DeviceInfo.appVersion,
            APIConstants.Parameters.DeviceRegistration.platform: APIConstants.DeviceInfo.platform,
            APIConstants.Parameters.DeviceRegistration.osVersion: APIConstants.DeviceInfo.osVersion,
            APIConstants.Parameters.DeviceRegistration.model: APIConstants.DeviceInfo.model
        ]

        debugPrint("📱 開始註冊設備: \(deviceId)")

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.deviceRegister,
            parameters: parameters,
            responseType: DeviceRegistrationResponse.self
        )
        .map { [weak self] response in
            self?.handleRegistrationSuccess(response)
            return response
        }
        .catch { [weak self] error in
            self?.handleRegistrationError(error)
            return Fail<DeviceRegistrationResponse, NetworkError>(error: error)
        }
        .eraseToAnyPublisher()
    }

    /// 自動註冊設備（應用啟動時調用）
    func autoRegisterIfNeeded() {
        _ = getOrCreateDeviceId()

        guard registrationStatus != .registered else {
            debugPrint("📱 設備已註冊，跳過自動註冊")
            return
        }

        debugPrint("📱 開始自動註冊設備")
        registerDevice()
            .sink(
                receiveCompletion: { completion in
                    switch completion {
                    case .finished:
                        debugPrint("📱 自動註冊完成")
                    case .failure(let error):
                        debugPrint("📱 自動註冊失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { response in
                    debugPrint("📱 自動註冊成功: \(response.message ?? "無訊息")")
                }
            )
            .store(in: &cancellables)
    }

    /// 檢查設備註冊狀態
    func checkRegistrationStatus() -> AnyPublisher<DeviceStatusResponse, NetworkError> {
        guard let deviceId = deviceId else {
            return Fail(error: NetworkError.invalidRequestData)
                .eraseToAnyPublisher()
        }

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.deviceInfo,
            parameters: [APIConstants.Parameters.DeviceRegistration.deviceId: deviceId],
            responseType: DeviceStatusResponse.self
        )
        .map { [weak self] response in
            if response.isRegistered {
                self?.registrationStatus = .registered
                self?.isDeviceRegistered = true
            } else {
                self?.registrationStatus = .notRegistered
                self?.isDeviceRegistered = false
            }
            return response
        }
        .eraseToAnyPublisher()
    }

    /// 清除設備註冊資訊（用於測試或重置）
    func clearRegistration() {
        userDefaults.removeObject(forKey: deviceIdKey)
        userDefaults.removeObject(forKey: deviceInfoKey)
        userDefaults.removeObject(forKey: registrationStatusKey)

        deviceId = nil
        deviceInfo = nil
        registrationStatus = .notRegistered
        isDeviceRegistered = false

        debugPrint("📱 清除設備註冊資訊")
    }

    // MARK: - Private Methods

    private func loadDeviceInfo() {
        // 載入設備ID
        if let savedDeviceId = userDefaults.string(forKey: deviceIdKey) {
            self.deviceId = savedDeviceId
        }

        // 載入註冊狀態
        if let statusString = userDefaults.string(forKey: registrationStatusKey),
           let status = RegistrationStatus(rawValue: statusString) {
            self.registrationStatus = status
            self.isDeviceRegistered = (status == .registered)
        }

        // 載入設備資訊
        if let data = userDefaults.data(forKey: deviceInfoKey) {
            do {
                self.deviceInfo = try JSONDecoder().decode(DeviceInfo.self, from: data)
            } catch {
                debugPrint("❌ 載入設備資訊失敗: \(error)")
            }
        }
    }

    private func collectDeviceInfo() -> DeviceInfo {
        let info = DeviceInfo(
            model: UIDevice.current.model,
            systemName: UIDevice.current.systemName,
            systemVersion: UIDevice.current.systemVersion,
            name: UIDevice.current.name,
            localizedModel: UIDevice.current.localizedModel,
            screenSize: UIScreen.main.bounds.size,
            appVersion: APIConstants.DeviceInfo.appVersion,
            buildNumber: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1",
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "com.fangs.rescuemap",
            locale: Locale.current.identifier,
            timezone: TimeZone.current.identifier
        )

        self.deviceInfo = info
        saveDeviceInfo(info)
        return info
    }

    private func saveDeviceInfo(_ info: DeviceInfo) {
        do {
            let data = try JSONEncoder().encode(info)
            userDefaults.set(data, forKey: deviceInfoKey)
        } catch {
            debugPrint("❌ 儲存設備資訊失敗: \(error)")
        }
    }

    private func handleRegistrationSuccess(_ response: DeviceRegistrationResponse) {
        registrationStatus = .registered
        isDeviceRegistered = true
        userDefaults.set(RegistrationStatus.registered.rawValue, forKey: registrationStatusKey)
        debugPrint("📱 設備註冊成功: \(response.message ?? "無訊息")")
    }

    private func handleRegistrationError(_ error: NetworkError) {
        registrationStatus = .failed
        isDeviceRegistered = false
        userDefaults.set(RegistrationStatus.failed.rawValue, forKey: registrationStatusKey)
        debugPrint("📱 設備註冊失敗: \(error.localizedDescription)")
    }

    private func setupObservers() {
        // 監聽應用進入前台時檢查註冊狀態（添加防抖動）
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.checkRegistrationStatusIfNeeded()
            }
            .store(in: &cancellables)
    }

    private func checkRegistrationStatusIfNeeded() {
        guard registrationStatus == .registered else { return }

        // 定期檢查註冊狀態（避免過於頻繁）
        let lastCheckKey = "LAST_STATUS_CHECK"
        let lastCheck = userDefaults.double(forKey: lastCheckKey)
        let now = Date().timeIntervalSince1970

        guard now - lastCheck > 3600 else { return } // 1小時檢查一次

        checkRegistrationStatus()
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { _ in
                    UserDefaults.standard.set(now, forKey: lastCheckKey)
                }
            )
            .store(in: &cancellables)
    }
}

// MARK: - Registration Status
enum RegistrationStatus: String, CaseIterable {
    case notRegistered = "not_registered"
    case registering = "registering"
    case registered = "registered"
    case failed = "failed"

    var displayName: String {
        switch self {
        case .notRegistered:
            return "未註冊"
        case .registering:
            return "註冊中"
        case .registered:
            return "已註冊"
        case .failed:
            return "註冊失敗"
        }
    }
}

// MARK: - Device Info
struct DeviceInfo: Codable {
    let model: String
    let systemName: String
    let systemVersion: String
    let name: String
    let localizedModel: String
    let screenSize: CGSize
    let appVersion: String
    let buildNumber: String
    let bundleIdentifier: String
    let locale: String
    let timezone: String

    func toDictionary() -> [String: Any] {
        return [
            "model": model,
            "systemName": systemName,
            "systemVersion": systemVersion,
            "name": name,
            "localizedModel": localizedModel,
            "screenWidth": screenSize.width,
            "screenHeight": screenSize.height,
            "appVersion": appVersion,
            "buildNumber": buildNumber,
            "bundleIdentifier": bundleIdentifier,
            "locale": locale,
            "timezone": timezone
        ]
    }
}

// MARK: - API Response Models
struct DeviceRegistrationResponse: Codable {
    let success: Bool
    let deviceId: String?
    let message: String?
    let registeredAt: Date?
}

struct DeviceStatusResponse: Codable {
    let deviceId: String
    let isRegistered: Bool
    let registeredAt: Date?
    let lastActiveAt: Date?
    let status: String
}