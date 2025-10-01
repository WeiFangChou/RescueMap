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
        case logistics = "後勤"
        case communication = "通訊"
        case transportation = "交通"
        case cooking = "炊事"
        case translation = "翻譯"
        case technical = "技術"

        var icon: String {
            switch self {
            case .medical: return "cross.fill"
            case .rescue: return "shield.fill"
            case .logistics: return "box.fill"
            case .communication: return "phone.fill"
            case .transportation: return "car.fill"
            case .cooking: return "fork.knife"
            case .translation: return "text.bubble.fill"
            case .technical: return "wrench.and.screwdriver.fill"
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
        VolunteerSkill(name: "物資管理", category: .logistics),
        VolunteerSkill(name: "行政作業", category: .logistics),
        VolunteerSkill(name: "無線電操作", category: .communication),
        VolunteerSkill(name: "大型車輛駕駛", category: .transportation),
        VolunteerSkill(name: "機車快遞", category: .transportation),
        VolunteerSkill(name: "大量烹飪", category: .cooking),
        VolunteerSkill(name: "英語翻譯", category: .translation),
        VolunteerSkill(name: "程式開發", category: .technical),
        VolunteerSkill(name: "無人機操作", category: .technical)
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
            skills: [VolunteerSkill.allSkills[3], VolunteerSkill.allSkills[9]],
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
            skills: [VolunteerSkill.allSkills[13], VolunteerSkill.allSkills[14]],
            location: "高雄市前鎮區",
            notes: "資訊工程師，無人機操作證照"
        )
    ]
}
