//
//  VolunteerMatchingService.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import CoreLocation
import Combine

// MARK: - 媒合結果模型
struct VolunteerMatch {
    let volunteer: Volunteer
    let score: Double
    let distance: CLLocationDistance
    let skillMatches: [VolunteerSkill.SkillCategory]
    let estimatedArrivalTime: TimeInterval
    let confidenceLevel: MatchConfidence
}

enum MatchConfidence {
    case excellent  // 90-100%
    case good      // 70-89%
    case fair      // 50-69%
    case poor      // 30-49%
    case veryPoor  // <30%

    var description: String {
        switch self {
        case .excellent: return "優秀匹配"
        case .good: return "良好匹配"
        case .fair: return "一般匹配"
        case .poor: return "較差匹配"
        case .veryPoor: return "極差匹配"
        }
    }

    var color: String {
        switch self {
        case .excellent: return "green"
        case .good: return "blue"
        case .fair: return "orange"
        case .poor: return "red"
        case .veryPoor: return "gray"
        }
    }
}

// MARK: - 媒合參數
struct MatchingParameters {
    let maxDistance: CLLocationDistance
    let maxVolunteers: Int
    let minScore: Double
    let prioritizeSkills: Bool
    let prioritizeDistance: Bool
    let includeInactiveVolunteers: Bool

    static let `default` = MatchingParameters(
        maxDistance: 50000, // 50公里
        maxVolunteers: 10,
        minScore: 0.3,
        prioritizeSkills: true,
        prioritizeDistance: true,
        includeInactiveVolunteers: false
    )

    static let emergency = MatchingParameters(
        maxDistance: 100000, // 100公里
        maxVolunteers: 20,
        minScore: 0.1,
        prioritizeSkills: false,
        prioritizeDistance: true,
        includeInactiveVolunteers: true
    )
}

// MARK: - 志工媒合服務
class VolunteerMatchingService: ObservableObject {
    static let shared = VolunteerMatchingService()

    @Published var currentMatches: [VolunteerMatch] = []
    @Published var isMatching = false
    @Published var lastMatchingError: Error?

    private let volunteerManager = VolunteerManager.shared
    private var cancellables = Set<AnyCancellable>()

    private init() {}

    // MARK: - 主要媒合方法

    /// 為災害要求尋找匹配的志工
    func findMatchingVolunteers(
        for request: DisasterRequest,
        parameters: MatchingParameters = .default
    ) -> AnyPublisher<[VolunteerMatch], NetworkError> {

        debugPrint("🔍 開始為災害要求 '\(request.title)' 尋找匹配志工")

        isMatching = true
        lastMatchingError = nil

        return volunteerManager.fetchVolunteers()
            .map { [weak self] volunteers in
                guard let self = self else { return [] }

                let filteredVolunteers = self.filterVolunteers(
                    volunteers,
                    for: request,
                    parameters: parameters
                )

                let matches = self.calculateMatches(
                    volunteers: filteredVolunteers,
                    request: request,
                    parameters: parameters
                )

                debugPrint("✅ 找到 \(matches.count) 個匹配志工")

                DispatchQueue.main.async {
                    self.currentMatches = matches
                    self.isMatching = false
                }

                return matches
            }
            .handleEvents(
                receiveCompletion: { [weak self] completion in
                    self?.isMatching = false
                    if case .failure(let error) = completion {
                        self?.lastMatchingError = error
                        debugPrint("❌ 志工媒合失敗: \(error.localizedDescription)")
                    }
                }
            )
            .eraseToAnyPublisher()
    }

    /// 快速緊急媒合
    func emergencyMatch(for request: DisasterRequest) -> AnyPublisher<[VolunteerMatch], NetworkError> {
        debugPrint("🚨 緊急媒合開始")
        return findMatchingVolunteers(for: request, parameters: .emergency)
    }

    // MARK: - 私有方法

    /// 篩選符合基本條件的志工
    private func filterVolunteers(
        _ volunteers: [Volunteer],
        for request: DisasterRequest,
        parameters: MatchingParameters
    ) -> [Volunteer] {

        return volunteers.filter { volunteer in
            // 活躍性檢查
            if !parameters.includeInactiveVolunteers && !volunteer.isActive {
                return false
            }

            // 距離檢查
            let distance = calculateDistance(
                from: request.location.coordinate,
                to: volunteer.location
            )

            if distance > parameters.maxDistance {
                return false
            }

            // 可用性檢查
            if !volunteer.isAvailable {
                return false
            }

            return true
        }
    }

    /// 計算媒合分數和排序
    private func calculateMatches(
        volunteers: [Volunteer],
        request: DisasterRequest,
        parameters: MatchingParameters
    ) -> [VolunteerMatch] {

        let matches: [VolunteerMatch] = volunteers.compactMap { volunteer in
            let match = calculateVolunteerMatch(
                volunteer: volunteer,
                request: request,
                parameters: parameters
            )

            // 過濾低分匹配
            return match.score >= parameters.minScore ? match : nil
        }

        // 排序：分數高的在前
        let sortedMatches = matches.sorted { $0.score > $1.score }

        // 限制數量
        let limitedMatches = Array(sortedMatches.prefix(parameters.maxVolunteers))

        return limitedMatches
    }

    /// 計算單個志工的媒合分數
    private func calculateVolunteerMatch(
        volunteer: Volunteer,
        request: DisasterRequest,
        parameters: MatchingParameters
    ) -> VolunteerMatch {

        let distance = calculateDistance(
            from: request.location.coordinate,
            to: volunteer.location
        )

        // 技能匹配
        let skillMatches = calculateSkillMatches(
            volunteerSkills: volunteer.skills,
            requiredSkills: request.requiredSkills
        )

        // 分數計算
        let score = calculateMatchScore(
            volunteer: volunteer,
            request: request,
            distance: distance,
            skillMatches: skillMatches,
            parameters: parameters
        )

        // 預估到達時間
        let estimatedArrival = estimateArrivalTime(distance: distance)

        // 信心等級
        let confidence = determineConfidence(score: score)

        return VolunteerMatch(
            volunteer: volunteer,
            score: score,
            distance: distance,
            skillMatches: skillMatches,
            estimatedArrivalTime: estimatedArrival,
            confidenceLevel: confidence
        )
    }

    /// 計算技能匹配
    private func calculateSkillMatches(
        volunteerSkills: [VolunteerSkill],
        requiredSkills: [String]
    ) -> [VolunteerSkill.SkillCategory] {

        let volunteerSkillCategories = Set(volunteerSkills.map { $0.category })
        let requiredSkillCategories = Set(requiredSkills.compactMap { skillString in
            VolunteerSkill.SkillCategory(rawValue: skillString)
        })

        return Array(volunteerSkillCategories.intersection(requiredSkillCategories))
    }

    /// 計算綜合匹配分數 (0.0 - 1.0)
    private func calculateMatchScore(
        volunteer: Volunteer,
        request: DisasterRequest,
        distance: CLLocationDistance,
        skillMatches: [VolunteerSkill.SkillCategory],
        parameters: MatchingParameters
    ) -> Double {

        var score: Double = 0.0

        // 1. 技能匹配分數 (0-40分)
        let skillScore: Double
        if request.requiredSkills.isEmpty {
            skillScore = 0.2 // 沒有特定技能要求時給予基礎分
        } else {
            let matchRatio = Double(skillMatches.count) / Double(request.requiredSkills.count)
            skillScore = min(matchRatio, 1.0) * 0.4
        }
        score += skillScore

        // 2. 距離分數 (0-30分)
        let maxDistance = parameters.maxDistance
        let distanceScore = max(0, (maxDistance - distance) / maxDistance) * 0.3
        score += distanceScore

        // 3. 志工評級分數 (0-20分)
        let ratingScore = Double(volunteer.rating) / 5.0 * 0.2
        score += ratingScore

        // 4. 可用性和活躍度分數 (0-10分)
        var availabilityScore: Double = 0
        if volunteer.isActive { availabilityScore += 0.05 }
        if volunteer.isAvailable { availabilityScore += 0.05 }
        score += availabilityScore

        // 5. 優先級加權
        switch request.priority {
        case .emergency:
            // 緊急情況下降低技能要求，提高距離權重
            if !parameters.prioritizeSkills {
                score = score - skillScore * 0.5 + distanceScore * 0.5
            }
        case .urgent:
            // 緊急情況稍微調整權重
            score += 0.02
        case .normal:
            // 正常情況維持標準權重
            break
        }

        return min(max(score, 0.0), 1.0)
    }

    /// 計算兩點間距離
    private func calculateDistance(
        from coordinate: LocationCoordinate,
        to address: String
    ) -> CLLocationDistance {
        // 這裡需要地理編碼將地址轉換為座標
        // 暫時使用模糊距離計算
        let fromLocation = CLLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )

        // 使用 LocationHelper 的模糊位置
        let toCoordinate = LocationHelper.fuzzLocation(address)
        let toLocation = CLLocation(
            latitude: toCoordinate.latitude,
            longitude: toCoordinate.longitude
        )

        return fromLocation.distance(from: toLocation)
    }

    /// 預估到達時間（基於距離和交通方式）
    private func estimateArrivalTime(distance: CLLocationDistance) -> TimeInterval {
        // 假設平均速度為 40 km/h (包含交通和準備時間)
        let averageSpeedKmh: Double = 40
        let averageSpeedMs: Double = averageSpeedKmh * 1000 / 3600

        let travelTime = distance / averageSpeedMs
        let preparationTime: TimeInterval = 600 // 10分鐘準備時間

        return travelTime + preparationTime
    }

    /// 確定信心等級
    private func determineConfidence(score: Double) -> MatchConfidence {
        switch score {
        case 0.9...1.0:
            return .excellent
        case 0.7..<0.9:
            return .good
        case 0.5..<0.7:
            return .fair
        case 0.3..<0.5:
            return .poor
        default:
            return .veryPoor
        }
    }
}

// MARK: - 媒合結果擴展
extension VolunteerMatch {
    var formattedDistance: String {
        let formatter = MeasurementFormatter()
        formatter.unitOptions = .providedUnit
        formatter.numberFormatter.maximumFractionDigits = 1

        if distance < 1000 {
            return formatter.string(from: Measurement(value: distance, unit: UnitLength.meters))
        } else {
            return formatter.string(from: Measurement(value: distance / 1000, unit: UnitLength.kilometers))
        }
    }

    var formattedArrivalTime: String {
        let hours = Int(estimatedArrivalTime) / 3600
        let minutes = Int(estimatedArrivalTime) % 3600 / 60

        if hours > 0 {
            return "\(hours)小時\(minutes)分鐘"
        } else {
            return "\(minutes)分鐘"
        }
    }

    var scorePercentage: String {
        return String(format: "%.0f%%", score * 100)
    }
}
