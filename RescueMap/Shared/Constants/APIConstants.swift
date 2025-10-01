//
//  APIConstants.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import UIKit

// MARK: - API Constants
struct APIConstants {

    // MARK: - Environment Configuration
    struct Environment {
        static let development = "http://localhost:8000"
        static let staging = "https://staging-api.rescuemap.com"
        static let production = "https://api.rescuemap.com"

        #if DEBUG
        static let current = development
        #else
        static let current = production
        #endif
    }

    // MARK: - API Endpoints
    struct Endpoints {
        private static let baseURL = Environment.current

        // Device Management
        static let deviceRegister = "\(baseURL)/api/device/register"
        static let deviceInfo = "\(baseURL)/api/device/info"

        // Disaster Requests
        static let disasterRequests = "\(baseURL)/api/disaster-requests"
        static let myRequests = "\(baseURL)/api/disaster-requests/my"

        // Volunteers
        static let volunteersPublic = "\(baseURL)/api/volunteers/public"
        static let volunteerContact = "\(baseURL)/api/volunteers/contact"
        static let volunteerMatching = "\(baseURL)/api/volunteers/matching"

        // Responses
        static let volunteerResponses = "\(baseURL)/api/volunteer-responses"
        static let requestResponses = "\(baseURL)/api/disaster-requests/responses"

        // Contact
        static let contact = "\(baseURL)/api/contact"

        // Location Services
        static let geocoding = "\(baseURL)/api/location/geocoding"
        static let reverseGeocoding = "\(baseURL)/api/location/reverse"

        // Helper methods
        static func disasterRequest(id: String) -> String {
            return "\(disasterRequests)/\(id)"
        }

        static func volunteerContact(requestId: String) -> String {
            return "\(volunteerContact)/\(requestId)"
        }

        static func requestResponses(requestId: String) -> String {
            return "\(requestResponses)/\(requestId)"
        }
    }

    // MARK: - HTTP Headers
    struct Headers {
        static let deviceId = "X-Device-ID"
        static let contentType = "Content-Type"
        static let userAgent = "User-Agent"
        static let appVersion = "X-App-Version"
        static let platform = "X-Platform"

        static let applicationJSON = "application/json"
        static let textPlain = "text/plain"
    }

    // MARK: - HTTP Methods
    struct HTTPMethod {
        static let GET = "GET"
        static let POST = "POST"
        static let PUT = "PUT"
        static let DELETE = "DELETE"
        static let PATCH = "PATCH"
    }

    // MARK: - Request Parameters
    struct Parameters {
        // Device Registration
        struct DeviceRegistration {
            static let deviceId = "deviceId"
            static let deviceInfo = "deviceInfo"
            static let appVersion = "appVersion"
            static let platform = "platform"
            static let osVersion = "osVersion"
            static let model = "model"
        }

        // Disaster Request
        struct DisasterRequest {
            static let title = "title"
            static let description = "description"
            static let priority = "priority"
            static let location = "location"
            static let requiredSkills = "requiredSkills"
            static let contactMethod = "contactMethod"
            static let maxVolunteers = "maxVolunteers"
            static let estimatedDuration = "estimatedDuration"
            static let notes = "notes"
        }

        // Volunteer Matching
        struct VolunteerMatching {
            static let requestId = "requestId"
            static let skills = "skills"
            static let location = "location"
            static let radius = "radius"
            static let maxResults = "maxResults"
        }

        // Queries
        struct Query {
            static let page = "page"
            static let limit = "limit"
            static let status = "status"
            static let priority = "priority"
            static let skills = "skills"
            static let location = "location"
            static let radius = "radius"
            static let sortBy = "sortBy"
            static let sortOrder = "sortOrder"
        }
    }

    // MARK: - Response Codes
    struct ResponseCode {
        static let success = 200
        static let created = 201
        static let noContent = 204
        static let badRequest = 400
        static let unauthorized = 401
        static let forbidden = 403
        static let notFound = 404
        static let conflict = 409
        static let internalServerError = 500
        static let serviceUnavailable = 503
    }

    // MARK: - Error Messages
    struct ErrorMessages {
        static let networkUnavailable = "網路連線不可用"
        static let requestTimeout = "請求逾時"
        static let serverError = "伺服器錯誤"
        static let invalidResponse = "無效的回應格式"
        static let deviceNotRegistered = "設備未註冊"
        static let unauthorizedAccess = "無權限存取"
        static let invalidRequestData = "請求資料格式錯誤"
        static let resourceNotFound = "找不到指定資源"
        static let duplicateRequest = "重複的請求"
        static let rateLimitExceeded = "請求頻率過高"
        static let maintenanceMode = "系統維護中"
    }

    // MARK: - Default Values
    struct Defaults {
        static let requestTimeout: TimeInterval = 30.0
        static let maxRetryAttempts = 3
        static let retryDelay: TimeInterval = 1.0
        static let pageSize = 20
        static let maxPageSize = 100
        static let defaultRadius = 10.0 // 公里
        static let maxRadius = 50.0 // 公里
        static let cacheExpiration: TimeInterval = 300 // 5分鐘
    }

    // MARK: - Device Info
    struct DeviceInfo {
        static var userAgent: String {
            let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
            let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
            let osVersion = UIDevice.current.systemVersion
            let model = UIDevice.current.model

            return "RescueMap/\(appVersion) (\(buildNumber)) iOS/\(osVersion) \(model)"
        }

        static var platform: String {
            return "iOS"
        }

        static var appVersion: String {
            return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        }

        static var osVersion: String {
            return UIDevice.current.systemVersion
        }

        static var model: String {
            return UIDevice.current.model
        }
    }

    // MARK: - Cache Keys
    struct CacheKeys {
        static let deviceRegistration = "device_registration"
        static let disasterRequests = "disaster_requests"
        static let volunteerMatches = "volunteer_matches"
        static let lastSyncTime = "last_sync_time"
    }
}
