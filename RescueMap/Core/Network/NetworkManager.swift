//
//  NetworkManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import Combine
import Network

// MARK: - Network Manager
class NetworkManager: ObservableObject {
    static let shared = NetworkManager()

    private let session: URLSession
    private var cancellables = Set<AnyCancellable>()

    // 網路監控
    private let networkMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "NetworkMonitor")
    @Published var isConnected = true

    // MARK: - Initialization
    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = APIConstants.Defaults.requestTimeout
        configuration.timeoutIntervalForResource = APIConstants.Defaults.requestTimeout * 2
        configuration.waitsForConnectivity = true

        self.session = URLSession(configuration: configuration)

        setupNetworkMonitoring()
    }

    deinit {
        networkMonitor.cancel()
        cancellables.removeAll()
    }

    private func setupNetworkMonitoring() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isConnected = path.status == .satisfied
                #if DEBUG
                debugPrint("🌐 網路狀態: \(path.status == .satisfied ? "已連接" : "未連接")")
                #endif
            }
        }
        networkMonitor.start(queue: monitorQueue)
    }

    // MARK: - Generic Request Method
    func request<T: Codable>(
        endpoint: String,
        method: String = APIConstants.HTTPMethod.GET,
        parameters: [String: Any]? = nil,
        headers: [String: String]? = nil,
        responseType: T.Type
    ) -> AnyPublisher<T, NetworkError> {

        guard let url = URL(string: endpoint) else {
            return Fail(error: NetworkError.invalidURL)
                .eraseToAnyPublisher()
        }

        var request = URLRequest(url: url)
        request.httpMethod = method

        // Add default headers
        request.setValue(APIConstants.Headers.applicationJSON, forHTTPHeaderField: APIConstants.Headers.contentType)
        request.setValue(APIConstants.DeviceInfo.userAgent, forHTTPHeaderField: APIConstants.Headers.userAgent)
        request.setValue(APIConstants.DeviceInfo.appVersion, forHTTPHeaderField: APIConstants.Headers.appVersion)
        request.setValue(APIConstants.DeviceInfo.platform, forHTTPHeaderField: APIConstants.Headers.platform)

        // Add device ID if available
        if let deviceId = DeviceManager.shared.deviceId {
            request.setValue(deviceId, forHTTPHeaderField: APIConstants.Headers.deviceId)
        }

        // Add custom headers
        headers?.forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }

        // Add parameters for POST/PUT requests
        if let parameters = parameters,
           method != APIConstants.HTTPMethod.GET {
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: parameters)
            } catch {
                return Fail(error: NetworkError.invalidRequestData)
                    .eraseToAnyPublisher()
            }
        }

        // Add parameters as query string for GET requests
        if let parameters = parameters,
           method == APIConstants.HTTPMethod.GET {
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            components?.queryItems = parameters.map { key, value in
                URLQueryItem(name: key, value: "\(value)")
            }
            if let newURL = components?.url {
                request.url = newURL
            }
        }

        debugPrint("🌐 API Request: \(method) \(endpoint)")
        if let httpBody = request.httpBody,
           let bodyString = String(data: httpBody, encoding: .utf8) {
            debugPrint("📤 Request Body: \(bodyString)")
        }

        return session.dataTaskPublisher(for: request)
            .tryMap { data, response in
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw NetworkError.invalidResponse
                }

                debugPrint("📥 API Response: \(httpResponse.statusCode) from \(endpoint)")

                // Handle different status codes
                switch httpResponse.statusCode {
                case 200...299:
                    return data
                case 400:
                    throw NetworkError.badRequest
                case 401:
                    throw NetworkError.unauthorized
                case 403:
                    throw NetworkError.forbidden
                case 404:
                    throw NetworkError.notFound
                case 409:
                    throw NetworkError.conflict
                case 429:
                    throw NetworkError.rateLimitExceeded
                case 500...599:
                    throw NetworkError.serverError
                default:
                    throw NetworkError.unknownError(httpResponse.statusCode)
                }
            }
            .decode(type: responseType, decoder: JSONDecoder.apiDecoder)
            .mapError { error in
                if let networkError = error as? NetworkError {
                    return networkError
                } else if error is DecodingError {
                    debugPrint("❌ Decoding Error: \(error)")
                    return NetworkError.decodingError
                } else {
                    debugPrint("❌ Network Error: \(error)")
                    return NetworkError.networkUnavailable
                }
            }
            .retry(APIConstants.Defaults.maxRetryAttempts)
            .eraseToAnyPublisher()
    }

    // MARK: - Convenience Methods

    func get<T: Codable>(
        endpoint: String,
        parameters: [String: Any]? = nil,
        responseType: T.Type
    ) -> AnyPublisher<T, NetworkError> {
        return request(
            endpoint: endpoint,
            method: APIConstants.HTTPMethod.GET,
            parameters: parameters,
            responseType: responseType
        )
    }

    func post<T: Codable>(
        endpoint: String,
        parameters: [String: Any]? = nil,
        responseType: T.Type
    ) -> AnyPublisher<T, NetworkError> {
        return request(
            endpoint: endpoint,
            method: APIConstants.HTTPMethod.POST,
            parameters: parameters,
            responseType: responseType
        )
    }

    func put<T: Codable>(
        endpoint: String,
        parameters: [String: Any]? = nil,
        responseType: T.Type
    ) -> AnyPublisher<T, NetworkError> {
        return request(
            endpoint: endpoint,
            method: APIConstants.HTTPMethod.PUT,
            parameters: parameters,
            responseType: responseType
        )
    }

    func delete<T: Codable>(
        endpoint: String,
        responseType: T.Type
    ) -> AnyPublisher<T, NetworkError> {
        return request(
            endpoint: endpoint,
            method: APIConstants.HTTPMethod.DELETE,
            responseType: responseType
        )
    }

    // MARK: - Upload with Progress
    func upload<T: Codable>(
        endpoint: String,
        data: Data,
        parameters: [String: Any]? = nil,
        responseType: T.Type,
        progressHandler: ((Double) -> Void)? = nil
    ) -> AnyPublisher<T, NetworkError> {

        guard let url = URL(string: endpoint) else {
            return Fail(error: NetworkError.invalidURL)
                .eraseToAnyPublisher()
        }

        var request = URLRequest(url: url)
        request.httpMethod = APIConstants.HTTPMethod.POST
        request.setValue(APIConstants.DeviceInfo.userAgent, forHTTPHeaderField: APIConstants.Headers.userAgent)

        if let deviceId = DeviceManager.shared.deviceId {
            request.setValue(deviceId, forHTTPHeaderField: APIConstants.Headers.deviceId)
        }

        return session.uploadTaskPublisher(for: request, from: data)
            .tryMap { data, response in
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw NetworkError.invalidResponse
                }

                guard 200...299 ~= httpResponse.statusCode else {
                    throw NetworkError.serverError
                }

                return data
            }
            .decode(type: responseType, decoder: JSONDecoder.apiDecoder)
            .mapError { error in
                if let networkError = error as? NetworkError {
                    return networkError
                } else {
                    return NetworkError.networkUnavailable
                }
            }
            .eraseToAnyPublisher()
    }
}

// MARK: - Network Error
enum NetworkError: Error, LocalizedError {
    case invalidURL
    case invalidRequestData
    case invalidResponse
    case networkUnavailable
    case decodingError
    case badRequest
    case unauthorized
    case forbidden
    case notFound
    case conflict
    case rateLimitExceeded
    case serverError
    case unknownError(Int)
    

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "無效的網址"
        case .invalidRequestData:
            return APIConstants.ErrorMessages.invalidRequestData
        case .invalidResponse:
            return APIConstants.ErrorMessages.invalidResponse
        case .networkUnavailable:
            return APIConstants.ErrorMessages.networkUnavailable
        case .decodingError:
            return APIConstants.ErrorMessages.invalidResponse
        case .badRequest:
            return APIConstants.ErrorMessages.invalidRequestData
        case .unauthorized:
            return APIConstants.ErrorMessages.unauthorizedAccess
        case .forbidden:
            return "存取被拒絕"
        case .notFound:
            return APIConstants.ErrorMessages.resourceNotFound
        case .conflict:
            return APIConstants.ErrorMessages.duplicateRequest
        case .rateLimitExceeded:
            return APIConstants.ErrorMessages.rateLimitExceeded
        case .serverError:
            return APIConstants.ErrorMessages.serverError
        case .unknownError(let code):
            return "未知錯誤 (代碼: \(code))"
        }
    }
}

// MARK: - Response Models
struct APIResponse<T: Codable>: Codable {
    let success: Bool
    let data: T?
    let message: String?
    let error: String?
}

struct EmptyResponse: Codable {
    // For endpoints that return empty responses
}

// MARK: - Extensions
extension JSONDecoder {
    static let apiDecoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()
}

extension JSONEncoder {
    static let apiEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }()
}

// MARK: - URLSession Extension for Upload Progress
extension URLSession {
    func uploadTaskPublisher(for request: URLRequest, from bodyData: Data) -> URLSession.DataTaskPublisher {
        return self.dataTaskPublisher(for: request)
    }
}
