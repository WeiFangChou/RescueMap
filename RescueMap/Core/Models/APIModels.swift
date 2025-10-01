//
//  APIModels.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  通用 API 模型，減少重複程式碼

import Foundation

// MARK: - Generic API Response
/// 通用 API 回應結構
struct APIResponse<T: Codable>: Codable {
    let success: Bool
    let message: String?
    let data: T?
    let timestamp: String?
    let requestId: String?
    let errorCode: String?

    enum CodingKeys: String, CodingKey {
        case success
        case message
        case data
        case timestamp
        case requestId = "request_id"
        case errorCode = "error_code"
    }
}

// MARK: - Paginated Response
/// 通用分頁回應結構
struct PaginatedData<T: Codable>: Codable {
    let items: [T]
    let total: Int
    let page: Int
    let pageSize: Int
    let totalPages: Int
    let hasNext: Bool
    let hasPrev: Bool

    enum CodingKeys: String, CodingKey {
        case items
        case total
        case page
        case pageSize = "page_size"
        case totalPages = "total_pages"
        case hasNext = "has_next"
        case hasPrev = "has_prev"
    }
}

// MARK: - Type Aliases for Common Responses
typealias PaginatedResponse<T: Codable> = APIResponse<PaginatedData<T>>
typealias SingleResponse<T: Codable> = APIResponse<T>
typealias EmptyResponse = APIResponse<EmptyData>

// MARK: - Empty Data
struct EmptyData: Codable {}

// MARK: - Error Response
struct APIError: Codable, LocalizedError {
    let success: Bool
    let message: String
    let errorCode: String?
    let errors: [ValidationError]?
    let timestamp: String?

    enum CodingKeys: String, CodingKey {
        case success
        case message
        case errorCode = "error_code"
        case errors
        case timestamp
    }

    var errorDescription: String? {
        return message
    }

    struct ValidationError: Codable {
        let field: String
        let message: String
        let code: String
    }
}

// MARK: - Request Protocols
/// 定義 API 請求的基本要求
protocol APIRequestable {
    associatedtype Response: Codable

    var endpoint: String { get }
    var method: String { get }
    var parameters: [String: Any]? { get }
    var headers: [String: String]? { get }
}

// MARK: - Response Handler Protocol
protocol ResponseHandler {
    func handleResponse<T: Codable>(_ response: APIResponse<T>) throws -> T
    func handleError(_ error: APIError) -> NetworkError
}

// MARK: - Default Response Handler
struct DefaultResponseHandler: ResponseHandler {
    func handleResponse<T: Codable>(_ response: APIResponse<T>) throws -> T {
        guard response.success else {
            throw NetworkError.serverError(response.message ?? "Unknown error")
        }

        guard let data = response.data else {
            throw NetworkError.invalidData
        }

        return data
    }

    func handleError(_ error: APIError) -> NetworkError {
        if let validationErrors = error.errors, !validationErrors.isEmpty {
            let errorMessages = validationErrors.map { $0.message }.joined(separator: ", ")
            return NetworkError.validationError(errorMessages)
        }

        return NetworkError.serverError(error.message)
    }
}

// MARK: - Pagination Request Parameters
struct PaginationParameters: Codable {
    let page: Int
    let pageSize: Int
    let sortBy: String?
    let sortOrder: String?

    enum CodingKeys: String, CodingKey {
        case page
        case pageSize = "page_size"
        case sortBy = "sort_by"
        case sortOrder = "sort_order"
    }

    init(page: Int = 1, pageSize: Int = 20, sortBy: String? = nil, sortOrder: String? = nil) {
        self.page = page
        self.pageSize = pageSize
        self.sortBy = sortBy
        self.sortOrder = sortOrder
    }

    var asDictionary: [String: Any] {
        var dict: [String: Any] = [
            "page": page,
            "page_size": pageSize
        ]

        if let sortBy = sortBy {
            dict["sort_by"] = sortBy
        }

        if let sortOrder = sortOrder {
            dict["sort_order"] = sortOrder
        }

        return dict
    }
}