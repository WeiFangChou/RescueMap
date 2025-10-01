//
//  VolunteerModels.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation

// MARK: - Volunteer Data Models
struct Volunteer: Identifiable, Codable {
    var id = UUID()
    var name: String
    var phone: String
    var email: String
    var skills: [VolunteerSkill]
    var location: String
    var availability: VolunteerAvailability
    var emergencyContact: EmergencyContact
    var registrationDate: Date
    var isActive: Bool
    var notes: String
    var rating: Double = 4.5
    var completedTasks: Int = 0
    var joinedDate: Date
    var bio: String = ""

    // 計算屬性
    var isAvailable: Bool {
        return isActive && !availability.emergencyOnly
    }

    var publicInfo: PublicVolunteerInfo {
        return PublicVolunteerInfo(from: self)
    }

    init(name: String, phone: String, email: String, skills: [VolunteerSkill] = [], location: String = "", availability: VolunteerAvailability = VolunteerAvailability(), emergencyContact: EmergencyContact = EmergencyContact(), notes: String = "", bio: String = "") {
        self.name = name
        self.phone = phone
        self.email = email
        self.skills = skills
        self.location = location
        self.availability = availability
        self.emergencyContact = emergencyContact
        self.registrationDate = Date()
        self.isActive = true
        self.notes = notes
        self.joinedDate = Date()
        self.bio = bio
    }
}

struct VolunteerSkill: Identifiable, Codable, Hashable {
    var id = UUID()
    let name: String
    let category: SkillCategory
    var experienceYears: Int = 1
    var isCertified: Bool = false

    // Implement Hashable
    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(category)
    }

    // Implement Equatable (required by Hashable)
    static func == (lhs: VolunteerSkill, rhs: VolunteerSkill) -> Bool {
        return lhs.name == rhs.name && lhs.category == rhs.category
    }

    enum SkillCategory: String, Codable, CaseIterable {
        case medical = "醫療"
        case rescue = "救援"
        case transportation = "交通"

        var icon: String {
            switch self {
            case .medical: return "cross.fill"
            case .rescue: return "shield.fill"
            case .transportation: return "car.fill"
            }
        }
    }

    static let allSkills: [VolunteerSkill] = [
        VolunteerSkill(name: "急救", category: .medical),
        VolunteerSkill(name: "護理", category: .medical),
        VolunteerSkill(name: "心理輔導", category: .medical),
        VolunteerSkill(name: "搜救", category: .rescue),
        VolunteerSkill(name: "登山", category: .rescue),
        VolunteerSkill(name: "潛水", category: .rescue),
        VolunteerSkill(name: "大型車輛駕駛", category: .transportation),
        VolunteerSkill(name: "機車快遞", category: .transportation)
    ]
}

struct VolunteerAvailability: Codable {
    var weekdays: [Bool] = Array(repeating: true, count: 7) // 週一到週日
    var timeSlots: [TimeSlot] = []
    var emergencyOnly: Bool = false

    struct TimeSlot: Codable, Identifiable {
        var id = UUID()
        var startTime: Date
        var endTime: Date
        var dayOfWeek: Int // 1-7, 週一到週日
    }
}

struct EmergencyContact: Codable {
    var name: String = ""
    var phone: String = ""
    var relationship: String = ""
}


// MARK: - Public Volunteer Info (for API)
struct PublicVolunteerInfo: Codable {
    let id: UUID
    let name: String
    let skills: [VolunteerSkill]
    let location: String
    let isActive: Bool
    let rating: Double
    let completedTasks: Int

    init(from volunteer: Volunteer) {
        self.id = volunteer.id
        self.name = volunteer.name
        self.skills = volunteer.skills
        self.location = volunteer.location
        self.isActive = volunteer.isActive
        self.rating = volunteer.rating
        self.completedTasks = volunteer.completedTasks
    }
}

// MARK: - API Response Models

struct VolunteerListResponse: Codable {
    let success: Bool
    let message: String?
    let data: VolunteerListData?
    let timestamp: String?
    let requestId: String?

    enum CodingKeys: String, CodingKey {
        case success
        case message
        case data
        case timestamp
        case requestId = "request_id"
    }
}

struct VolunteerListData: Codable {
    let items: [Volunteer]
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

// MARK: - Volunteer Response (for disaster requests)
struct VolunteerResponse: Codable, Identifiable {
    let id: Int
    let requestId: Int
    let volunteerId: Int?
    let volunteerName: String
    let skills: [String]
    let message: String?
    let contactInfo: ContactInfo?
    let status: String
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case requestId = "request_id"
        case volunteerId = "volunteer_id"
        case volunteerName = "volunteer_name"
        case skills
        case message
        case contactInfo = "contact_info"
        case status
        case createdAt = "created_at"
    }
}

struct ContactInfo: Codable {
    let phone: String?
    let email: String?
    let preferredContact: String?

    enum CodingKeys: String, CodingKey {
        case phone
        case email
        case preferredContact = "preferred_contact"
    }
}

struct VolunteerResponseListResponse: Codable {
    let success: Bool
    let data: VolunteerResponseListData?
    let message: String?
}

struct VolunteerResponseListData: Codable {
    let items: [VolunteerResponse]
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

// MARK: - Contact Message
struct ContactMessage: Codable {
    let name: String
    let email: String?
    let phone: String?
    let subject: String
    let message: String
    let type: String // "general", "volunteer", "request", "feedback"
}

struct ContactMessageResponse: Codable {
    let success: Bool
    let message: String?
    let data: ContactMessageData?
}

struct ContactMessageData: Codable {
    let id: Int
    let status: String
}

// MARK: - Volunteer Response Creation Response
struct VolunteerResponseResponse: Codable {
    let success: Bool
    let message: String?
    let data: VolunteerResponse?
}

// MARK: - Volunteer Contact Info
struct VolunteerContact: Codable, Identifiable {
    let id: Int
    let volunteerId: Int?
    let volunteerName: String
    let phone: String?
    let email: String?
    let preferredContact: String?
    let skills: [String]
    let message: String?
    let responseDate: String

    enum CodingKeys: String, CodingKey {
        case id
        case volunteerId = "volunteer_id"
        case volunteerName = "volunteer_name"
        case phone
        case email
        case preferredContact = "preferred_contact"
        case skills
        case message
        case responseDate = "response_date"
    }
}

struct VolunteerContactResponse: Codable {
    let success: Bool
    let message: String?
    let data: [VolunteerContact]?
}

// MARK: - Create Volunteer Response Request
struct CreateVolunteerResponseRequest: Codable {
    let requestId: Int
    let volunteerName: String
    let skills: [String]
    let message: String?
    let phone: String?
    let email: String?
    let preferredContact: String?

    enum CodingKeys: String, CodingKey {
        case requestId = "request_id"
        case volunteerName = "volunteer_name"
        case skills
        case message
        case phone
        case email
        case preferredContact = "preferred_contact"
    }
}

// MARK: - Sample Data
extension Volunteer {
    static let sampleData: [Volunteer] = [
        Volunteer(
            name: "陳志明",
            phone: "0912-345-678",
            email: "chen@example.com",
            skills: [VolunteerSkill.allSkills[0], VolunteerSkill.allSkills[3]],
            location: "台北市中正區",
            notes: "有10年急救經驗，曾參與921救災"
        ),
        Volunteer(
            name: "李美華",
            phone: "0923-456-789",
            email: "li@example.com",
            skills: [VolunteerSkill.allSkills[1], VolunteerSkill.allSkills[6]],
            location: "新北市板橋區",
            notes: "護理師，具備英語溝通能力"
        ),
        Volunteer(
            name: "王大勇",
            phone: "0934-567-890",
            email: "wang@example.com",
            skills: [VolunteerSkill.allSkills[3], VolunteerSkill.allSkills[4]],
            location: "桃園市中壢區",
            notes: "山岳救援隊成員，擁有大型車駕照"
        ),
        Volunteer(
            name: "林小玉",
            phone: "0945-678-901",
            email: "lin@example.com",
            skills: [VolunteerSkill.allSkills[2], VolunteerSkill.allSkills[7]],
            location: "台中市西屯區",
            notes: "心理師，擅長災後心理重建"
        ),
        Volunteer(
            name: "張技術",
            phone: "0956-789-012",
            email: "zhang@example.com",
            skills: [VolunteerSkill.allSkills[4], VolunteerSkill.allSkills[4]],
            location: "高雄市前鎮區",
            notes: "資訊工程師，無人機操作證照"
        )
    ]
}
