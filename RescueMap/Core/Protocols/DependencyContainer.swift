//
//  DependencyContainer.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  依賴注入容器，減少 Singleton 使用，提高可測試性

import Foundation
import SwiftUI

// MARK: - Service Protocol
protocol ServiceProtocol {
    func setup()
    func tearDown()
}

// MARK: - Dependency Container
final class DependencyContainer: ObservableObject {
    static let shared = DependencyContainer()

    // Services
    private(set) var networkService: NetworkServiceProtocol
    private(set) var cacheService: CacheServiceProtocol
    private(set) var deviceService: DeviceServiceProtocol

    // Managers
    private(set) var disasterRequestManager: DisasterRequestManagerProtocol
    private(set) var volunteerManager: VolunteerManagerProtocol
    private(set) var notificationManager: NotificationManagerProtocol

    // For testing - allow injection
    init(
        networkService: NetworkServiceProtocol? = nil,
        cacheService: CacheServiceProtocol? = nil,
        deviceService: DeviceServiceProtocol? = nil
    ) {
        // Use injected services or create defaults
        self.networkService = networkService ?? NetworkService()
        self.cacheService = cacheService ?? CacheService()
        self.deviceService = deviceService ?? DeviceService()

        // Create managers with injected services
        self.disasterRequestManager = DisasterRequestManagerImpl(
            networkService: self.networkService,
            cacheService: self.cacheService
        )

        self.volunteerManager = VolunteerManagerImpl(
            networkService: self.networkService,
            cacheService: self.cacheService
        )

        self.notificationManager = NotificationManagerImpl()
    }

    /// Setup all services
    func setup() {
        (networkService as? ServiceProtocol)?.setup()
        (cacheService as? ServiceProtocol)?.setup()
        (deviceService as? ServiceProtocol)?.setup()
    }

    /// Tear down all services
    func tearDown() {
        (networkService as? ServiceProtocol)?.tearDown()
        (cacheService as? ServiceProtocol)?.tearDown()
        (deviceService as? ServiceProtocol)?.tearDown()
    }

    /// Reset container for testing
    func reset(with configuration: DependencyConfiguration = .default) {
        tearDown()
        configure(with: configuration)
        setup()
    }

    private func configure(with configuration: DependencyConfiguration) {
        switch configuration {
        case .default:
            // Use production services
            break
        case .testing:
            // Use mock services for testing
            self.networkService = MockNetworkService()
            self.cacheService = MockCacheService()
        case .preview:
            // Use preview data services
            self.networkService = PreviewNetworkService()
        }
    }
}

// MARK: - Configuration Types
enum DependencyConfiguration {
    case `default`
    case testing
    case preview
}

// MARK: - Service Protocols
protocol NetworkServiceProtocol {
    func get<T: Codable>(endpoint: String, parameters: [String: Any]?) -> AnyPublisher<T, NetworkError>
    func post<T: Codable>(endpoint: String, parameters: Any?) -> AnyPublisher<T, NetworkError>
    func put<T: Codable>(endpoint: String, parameters: Any?) -> AnyPublisher<T, NetworkError>
    func delete(endpoint: String) -> AnyPublisher<EmptyResponse, NetworkError>
}

protocol CacheServiceProtocol {
    func save<T: Codable>(_ object: T, for key: String)
    func load<T: Codable>(_ type: T.Type, for key: String) -> T?
    func remove(for key: String)
    func clearAll()
}

protocol DeviceServiceProtocol {
    var deviceId: String? { get }
    func register() -> AnyPublisher<DeviceRegistrationResponse, NetworkError>
    func updateDeviceInfo()
}

// MARK: - Manager Protocols
protocol DisasterRequestManagerProtocol: ObservableObject {
    var disasterRequests: [DisasterRequest] { get }
    var myRequests: [DisasterRequest] { get }
    var isLoading: Bool { get }

    func fetchAllRequests() -> AnyPublisher<[DisasterRequest], NetworkError>
    func fetchMyRequests() -> AnyPublisher<[DisasterRequest], NetworkError>
    func createRequest(_ request: DisasterRequest) -> AnyPublisher<DisasterRequest, NetworkError>
    func updateRequest(_ request: DisasterRequest) -> AnyPublisher<DisasterRequest, NetworkError>
    func deleteRequest(requestId: Int) -> AnyPublisher<EmptyResponse, NetworkError>
}

protocol VolunteerManagerProtocol: ObservableObject {
    var volunteers: [Volunteer] { get }
    var isLoading: Bool { get }

    func fetchPublicVolunteers(page: Int, pageSize: Int) -> AnyPublisher<[Volunteer], NetworkError>
    func addVolunteer(_ volunteer: Volunteer)
    func updateVolunteer(_ volunteer: Volunteer)
    func deleteVolunteer(_ volunteer: Volunteer)
}

protocol NotificationManagerProtocol: ObservableObject {
    func requestPermission()
    func sendLocalNotification(title: String, body: String)
    func scheduleNotification(title: String, body: String, date: Date)
}

// MARK: - Environment Key
struct DependencyContainerKey: EnvironmentKey {
    static let defaultValue = DependencyContainer.shared
}

extension EnvironmentValues {
    var dependencies: DependencyContainer {
        get { self[DependencyContainerKey.self] }
        set { self[DependencyContainerKey.self] = newValue }
    }
}

// MARK: - View Modifier for Injection
struct InjectDependencies: ViewModifier {
    let container: DependencyContainer

    func body(content: Content) -> some View {
        content
            .environmentObject(container)
            .environment(\.dependencies, container)
    }
}

extension View {
    func injectDependencies(_ container: DependencyContainer = .shared) -> some View {
        modifier(InjectDependencies(container: container))
    }
}