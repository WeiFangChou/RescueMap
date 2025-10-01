//
//  VolunteerManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation
import Combine

class VolunteerManager: ObservableObject {
    static let shared = VolunteerManager()

    @Published var volunteers: [Volunteer] = []

    private let userDefaults = UserDefaults.standard
    private let volunteersKey = "VOLUNTEERS_DATA"

    private init() {
        loadVolunteers()
    }

    // MARK: - Public Methods

    func addVolunteer(_ volunteer: Volunteer) {
        volunteers.append(volunteer)
        saveVolunteers()
        debugPrint("✅ 新增志工: \(volunteer.name)")
    }

    func updateVolunteer(_ volunteer: Volunteer) {
        if let index = volunteers.firstIndex(where: { $0.id == volunteer.id }) {
            volunteers[index] = volunteer
            saveVolunteers()
            debugPrint("✏️ 更新志工: \(volunteer.name)")
        }
    }

    func deleteVolunteer(_ volunteer: Volunteer) {
        volunteers.removeAll { $0.id == volunteer.id }
        saveVolunteers()
        debugPrint("🗑️ 刪除志工: \(volunteer.name)")
    }

    func toggleVolunteerStatus(_ volunteer: Volunteer) {
        if let index = volunteers.firstIndex(where: { $0.id == volunteer.id }) {
            volunteers[index].isActive.toggle()
            saveVolunteers()
            debugPrint("🔄 切換志工狀態: \(volunteer.name) -> \(volunteers[index].isActive ? "活躍" : "停用")")
        }
    }

    func getVolunteersBySkill(_ skillCategory: VolunteerSkill.SkillCategory) -> [Volunteer] {
        return volunteers.filter { volunteer in
            volunteer.skills.contains { $0.category == skillCategory }
        }
    }

    func getActiveVolunteers() -> [Volunteer] {
        return volunteers.filter(\.isActive)
    }

    func searchVolunteers(query: String) -> [Volunteer] {
        guard !query.isEmpty else { return volunteers }

        return volunteers.filter { volunteer in
            volunteer.name.localizedCaseInsensitiveContains(query) ||
            volunteer.location.localizedCaseInsensitiveContains(query) ||
            volunteer.phone.contains(query) ||
            volunteer.email.localizedCaseInsensitiveContains(query) ||
            volunteer.skills.contains { skill in
                skill.name.localizedCaseInsensitiveContains(query)
            }
        }
    }

    /// 獲取公開志工列表（從 API）
    func fetchPublicVolunteers(page: Int = 1, pageSize: Int = 20) -> AnyPublisher<[Volunteer], NetworkError> {
        let parameters = [
            "page": page,
            "page_size": pageSize
        ]

        debugPrint("📋 獲取公開志工列表 - 第 \(page) 頁")

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.volunteersPublic,
            parameters: parameters,
            responseType: VolunteerListResponse.self
        )
        .map { [weak self] response in
            let volunteers = response.data?.items ?? []
            if page == 1 {
                // 第一頁時替換所有數據
                self?.volunteers = volunteers
            } else {
                // 其他頁面時追加數據
                self?.volunteers.append(contentsOf: volunteers)
            }
            self?.saveVolunteers()
            return volunteers
        }
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    /// 獲取本地緩存的志工列表
    func getCachedVolunteers() -> AnyPublisher<[Volunteer], NetworkError> {
        return Just(volunteers)
            .setFailureType(to: NetworkError.self)
            .eraseToAnyPublisher()
    }

    // MARK: - Private Methods

    func loadVolunteers() {
        if let data = userDefaults.data(forKey: volunteersKey) {
            do {
                volunteers = try JSONDecoder().decode([Volunteer].self, from: data)
                debugPrint("📋 載入志工資料: \(volunteers.count) 筆")
            } catch {
                debugPrint("❌ 載入志工資料失敗: \(error)")
                loadSampleData()
            }
        } else {
            loadSampleData()
        }
    }

    private func saveVolunteers() {
        do {
            let data = try JSONEncoder().encode(volunteers)
            userDefaults.set(data, forKey: volunteersKey)
            debugPrint("💾 儲存志工資料: \(volunteers.count) 筆")
        } catch {
            debugPrint("❌ 儲存志工資料失敗: \(error)")
        }
    }

    private func loadSampleData() {
        volunteers = Volunteer.sampleData
        saveVolunteers()
        debugPrint("🎯 載入範例志工資料")
    }

    // MARK: - Statistics

    func getStatistics() -> VolunteerStatistics {
        let activeCount = volunteers.filter(\.isActive).count
        let inactiveCount = volunteers.count - activeCount

        var skillCounts: [VolunteerSkill.SkillCategory: Int] = [:]
        for category in VolunteerSkill.SkillCategory.allCases {
            skillCounts[category] = volunteers.filter { volunteer in
                volunteer.skills.contains { $0.category == category }
            }.count
        }

        let totalDays = volunteers.map {
            Calendar.current.dateComponents([.day], from: $0.registrationDate, to: Date()).day ?? 0
        }.reduce(0, +)
        let averageDays = volunteers.isEmpty ? 0 : totalDays / volunteers.count

        return VolunteerStatistics(
            totalVolunteers: volunteers.count,
            activeVolunteers: activeCount,
            inactiveVolunteers: inactiveCount,
            averageRegistrationDays: averageDays,
            skillDistribution: skillCounts
        )
    }
}

struct VolunteerStatistics {
    let totalVolunteers: Int
    let activeVolunteers: Int
    let inactiveVolunteers: Int
    let averageRegistrationDays: Int
    let skillDistribution: [VolunteerSkill.SkillCategory: Int]
}