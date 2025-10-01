//
//  DisasterRequestModels.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import MapKit

// MARK: - Disaster Request Models

struct DisasterRequest: Identifiable, Codable {
    var id = UUID()
    var title: String
    var description: String
    var priority: RequestPriority
    var status: RequestStatus
    var location: RequestLocation
    var requiredSkills: [VolunteerSkill.SkillCategory]
    var contactMethod: ContactMethod
    var creatorDeviceId: String
    var createdAt: Date
    var updatedAt: Date
    var estimatedDuration: TimeInterval?
    var maxVolunteers: Int
    var currentVolunteers: Int
    var notes: String

    init(title: String, description: String, priority: RequestPriority, location: RequestLocation, requiredSkills: [VolunteerSkill.SkillCategory], contactMethod: ContactMethod, creatorDeviceId: String, maxVolunteers: Int = 5, notes: String = "") {
        self.title = title
        self.description = description
        self.priority = priority
        self.status = .pending
        self.location = location
        self.requiredSkills = requiredSkills
        self.contactMethod = contactMethod
        self.creatorDeviceId = creatorDeviceId
        self.createdAt = Date()
        self.updatedAt = Date()
        self.maxVolunteers = maxVolunteers
        self.currentVolunteers = 0
        self.notes = notes
    }
}

// MARK: - Request Priority
enum RequestPriority: String, CaseIterable, Codable {
    case emergency = "緊急"
    case urgent = "急迫"
    case normal = "一般"

    var color: String {
        switch self {
        case .emergency:
            return "red"
        case .urgent:
            return "orange"
        case .normal:
            return "blue"
        }
    }

    var icon: String {
        switch self {
        case .emergency:
            return "exclamationmark.triangle.fill"
        case .urgent:
            return "clock.fill"
        case .normal:
            return "info.circle.fill"
        }
    }

    var sortOrder: Int {
        switch self {
        case .emergency: return 3
        case .urgent: return 2
        case .normal: return 1
        }
    }
}

// MARK: - Request Status
enum RequestStatus: String, CaseIterable, Codable {
    case pending = "等待中"
    case active = "進行中"
    case matched = "已媒合"
    case completed = "已完成"
    case cancelled = "已取消"

    var color: String {
        switch self {
        case .pending:
            return "gray"
        case .active:
            return "blue"
        case .matched:
            return "green"
        case .completed:
            return "purple"
        case .cancelled:
            return "secondary"
        }
    }

    var icon: String {
        switch self {
        case .pending:
            return "clock"
        case .active:
            return "play.circle.fill"
        case .matched:
            return "checkmark.circle.fill"
        case .completed:
            return "flag.checkered"
        case .cancelled:
            return "xmark.circle.fill"
        }
    }
}

// MARK: - Contact Method
enum ContactMethod: String, CaseIterable, Codable {
    case app = "應用程式內"
    case phone = "電話"
    case email = "電子郵件"
    case any = "任何方式"

    var icon: String {
        switch self {
        case .app:
            return "app.fill"
        case .phone:
            return "phone.fill"
        case .email:
            return "envelope.fill"
        case .any:
            return "person.2.fill"
        }
    }
}

// MARK: - Request Location
struct RequestLocation: Codable {
    var coordinate: LocationCoordinate
    var address: String
    var city: String
    var district: String?
    var landmark: String?

    var displayAddress: String {
        var components: [String] = []
        if !city.isEmpty { components.append(city) }
        if let district = district, !district.isEmpty { components.append(district) }
        if !address.isEmpty { components.append(address) }
        if let landmark = landmark, !landmark.isEmpty { components.append("(\(landmark))") }
        return components.joined(separator: "")
    }

    var clLocationCoordinate: CLLocationCoordinate2D {
        return CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}

struct LocationCoordinate: Codable {
    var latitude: Double
    var longitude: Double

    init(from coordinate: CLLocationCoordinate2D) {
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
    }

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

// MARK: - Public Volunteer Info (for non-creators)
struct PublicVolunteerInfo: Identifiable, Codable {
    var id: UUID
    var name: String
    var skills: [VolunteerSkill]
    var generalLocation: String // 不包含詳細地址
    var availability: VolunteerAvailability
    var isActive: Bool
    var experienceYears: Int?
    var rating: Double?
    var completedRequests: Int

    init(from volunteer: Volunteer) {
        self.id = volunteer.id
        self.name = volunteer.name
        self.skills = volunteer.skills
        // 只顯示城市和區域，不顯示詳細地址
        let components = volunteer.location.components(separatedBy: CharacterSet(charactersIn: "市區"))
        self.generalLocation = components.count > 1 ? "\(components[0])市\(components[1])區" : volunteer.location
        self.availability = volunteer.availability
        self.isActive = volunteer.isActive
        self.experienceYears = nil // 可以從其他資料計算
        self.rating = nil // 評分系統暫未實作
        self.completedRequests = 0 // 完成的要求數量暫未實作
    }
}

// MARK: - Volunteer Response
struct VolunteerResponse: Identifiable, Codable {
    var id = UUID()
    var requestId: UUID
    var volunteerId: UUID
    var deviceId: String
    var message: String
    var responseTime: Date
    var isAccepted: Bool?
    var estimatedArrival: Date?

    init(requestId: UUID, volunteerId: UUID, deviceId: String, message: String) {
        self.requestId = requestId
        self.volunteerId = volunteerId
        self.deviceId = deviceId
        self.message = message
        self.responseTime = Date()
    }
}

// MARK: - Sample Data
extension DisasterRequest {
    static let sampleData: [DisasterRequest] = [
        DisasterRequest(
            title: "颱風後清理協助",
            description: "家中院子被颱風吹倒許多樹枝，需要人手協助清理",
            priority: .normal,
            location: RequestLocation(
                coordinate: LocationCoordinate(latitude: 25.0330, longitude: 121.5654),
                address: "中正路123號",
                city: "台北市",
                district: "大安區"
            ),
            requiredSkills: [.logistics, .technical],
            contactMethod: .any,
            creatorDeviceId: "sample-device-1",
            maxVolunteers: 3,
            notes: "需要自備工具"
        ),
        DisasterRequest(
            title: "急需醫療協助",
            description: "家中長者身體不適，需要醫療專業人員協助",
            priority: .emergency,
            location: RequestLocation(
                coordinate: LocationCoordinate(latitude: 25.0478, longitude: 121.5318),
                address: "民生東路456號",
                city: "台北市",
                district: "松山區"
            ),
            requiredSkills: [.medical],
            contactMethod: .phone,
            creatorDeviceId: "sample-device-2",
            maxVolunteers: 1,
            notes: "請盡快聯絡"
        ),
        DisasterRequest(
            title: "物資運送支援",
            description: "社區需要運送救災物資到偏遠地區",
            priority: .urgent,
            location: RequestLocation(
                coordinate: LocationCoordinate(latitude: 24.9739, longitude: 121.5419),
                address: "光復南路789號",
                city: "台北市",
                district: "信義區"
            ),
            requiredSkills: [.transportation, .logistics],
            contactMethod: .app,
            creatorDeviceId: "sample-device-3",
            maxVolunteers: 2,
            notes: "需要大型車輛"
        )
    ]
}