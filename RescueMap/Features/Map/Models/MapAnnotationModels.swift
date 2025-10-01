//
//  MapAnnotationModels.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import MapKit
import SwiftUI

// MARK: - Disaster Request Annotation
class DisasterRequestAnnotation: MKPointAnnotation {
    let request: DisasterRequest

    init(request: DisasterRequest) {
        self.request = request
        super.init()

        self.coordinate = request.location.clLocationCoordinate
        self.title = request.title
        self.subtitle = "\(request.priority.rawValue) - \(request.location.displayAddress)"
    }

    var priorityColor: UIColor {
        switch request.priority {
        case .emergency:
            return UIColor.systemRed
        case .urgent:
            return UIColor.systemOrange
        case .normal:
            return UIColor.systemBlue
        }
    }

    var statusColor: UIColor {
        switch request.status {
        case .pending:
            return UIColor.systemGray
        case .active:
            return UIColor.systemBlue
        case .matched:
            return UIColor.systemGreen
        case .completed:
            return UIColor.systemPurple
        case .cancelled:
            return UIColor.systemGray2
        }
    }
}

// MARK: - Volunteer Annotation
class VolunteerAnnotation: MKPointAnnotation {
    let volunteer: Volunteer
    let publicInfo: PublicVolunteerInfo

    init(volunteer: Volunteer) {
        self.volunteer = volunteer
        self.publicInfo = PublicVolunteerInfo(from: volunteer)
        super.init()

        // 使用模糊位置保護隱私
        let fuzzedLocation = LocationHelper.fuzzLocation(volunteer.location)
        self.coordinate = fuzzedLocation
        self.title = volunteer.name
        self.subtitle = "\(volunteer.skills.count) 項技能 - \(publicInfo.generalLocation)"
    }

    var isActiveColor: UIColor {
        return volunteer.isActive ? UIColor.systemGreen : UIColor.systemGray
    }
}

// MARK: - Location Helper
struct LocationHelper {
    /// 模糊化志工位置以保護隱私
    static func fuzzLocation(_ address: String) -> CLLocationCoordinate2D {
        // 這裡應該使用地理編碼將地址轉換為座標
        // 並添加隨機偏移來保護隱私

        // 暫時返回台北市中心附近的隨機位置
        let baseLat = 25.0330
        let baseLon = 121.5654

        // 添加 ±0.01 度的隨機偏移（約 1 公里）
        let latOffset = Double.random(in: -0.01...0.01)
        let lonOffset = Double.random(in: -0.01...0.01)

        return CLLocationCoordinate2D(
            latitude: baseLat + latOffset,
            longitude: baseLon + lonOffset
        )
    }

    /// 計算兩點之間的距離
    static func distance(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> CLLocationDistance {
        let fromLocation = CLLocation(latitude: from.latitude, longitude: from.longitude)
        let toLocation = CLLocation(latitude: to.latitude, longitude: to.longitude)
        return fromLocation.distance(from: toLocation)
    }
}

// MARK: - Map Filter Extension
extension MapFilterManager {

    /// 篩選災害要求標記
    func filterDisasterRequests(_ requests: [DisasterRequest]) -> [DisasterRequest] {
        return requests.filter { request in
            // 搜尋文字篩選
            if !searchText.isEmpty {
                let searchMatch = request.title.localizedCaseInsensitiveContains(searchText) ||
                                request.description.localizedCaseInsensitiveContains(searchText) ||
                                request.location.displayAddress.localizedCaseInsensitiveContains(searchText)

                if !searchMatch {
                    return false
                }
            }

            // 優先級篩選
            if let selectedPriority = selectedPriority,
               request.priority != selectedPriority {
                return false
            }

            // 狀態篩選
            if let selectedStatus = selectedStatus,
               request.status != selectedStatus {
                return false
            }

            // 技能篩選
            if !selectedSkills.isEmpty {
                let hasMatchingSkill = selectedSkills.contains { skill in
                    request.requiredSkills.contains(skill.rawValue)
                }
                if !hasMatchingSkill {
                    return false
                }
            }

            return true
        }
    }

    /// 篩選志工標記
    func filterVolunteers(_ volunteers: [Volunteer]) -> [Volunteer] {
        return volunteers.filter { volunteer in
            // 只顯示活躍志工
            guard volunteer.isActive else { return false }

            // 搜尋文字篩選
            if !searchText.isEmpty {
                let searchMatch = volunteer.name.localizedCaseInsensitiveContains(searchText) ||
                                volunteer.location.localizedCaseInsensitiveContains(searchText) ||
                                volunteer.skills.contains { skill in
                                    skill.name.localizedCaseInsensitiveContains(searchText)
                                }

                if !searchMatch {
                    return false
                }
            }

            // 技能篩選
            if !selectedSkills.isEmpty {
                let hasMatchingSkill = selectedSkills.contains { skill in
                    volunteer.skills.contains { volunteerSkill in
                        volunteerSkill.category == skill
                    }
                }
                if !hasMatchingSkill {
                    return false
                }
            }

            return true
        }
    }
}


// MARK: - Map Annotation View Models
struct DisasterRequestMapViewModel {
    let requests: [DisasterRequest]
    let annotations: [DisasterRequestAnnotation]

    init(requests: [DisasterRequest]) {
        self.requests = requests
        self.annotations = requests.map { DisasterRequestAnnotation(request: $0) }
    }

    func annotation(for request: DisasterRequest) -> DisasterRequestAnnotation? {
        return annotations.first { $0.request.id == request.id }
    }
}

struct VolunteerMapViewModel {
    let volunteers: [Volunteer]
    let annotations: [VolunteerAnnotation]

    init(volunteers: [Volunteer]) {
        self.volunteers = volunteers
        self.annotations = volunteers.map { VolunteerAnnotation(volunteer: $0) }
    }

    func annotation(for volunteer: Volunteer) -> VolunteerAnnotation? {
        return annotations.first { $0.volunteer.id == volunteer.id }
    }
}

// MARK: - Map Region Helper
struct MapRegionHelper {
    /// 計算包含所有標記的地圖區域
    static func region(for annotations: [MKAnnotation], padding: Double = 0.01) -> MKCoordinateRegion {
        guard !annotations.isEmpty else {
            // 預設台北市區域
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 25.0330, longitude: 121.5654),
                span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
            )
        }

        if annotations.count == 1 {
            return MKCoordinateRegion(
                center: annotations[0].coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        }

        let coordinates = annotations.map { $0.coordinate }
        let minLat = coordinates.map { $0.latitude }.min()!
        let maxLat = coordinates.map { $0.latitude }.max()!
        let minLon = coordinates.map { $0.longitude }.min()!
        let maxLon = coordinates.map { $0.longitude }.max()!

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )

        let span = MKCoordinateSpan(
            latitudeDelta: (maxLat - minLat) + padding,
            longitudeDelta: (maxLon - minLon) + padding
        )

        return MKCoordinateRegion(center: center, span: span)
    }

    /// 計算適合顯示災害要求的地圖區域
    static func regionForDisasterRequests(_ requests: [DisasterRequest], padding: Double = 0.01) -> MKCoordinateRegion {
        let annotations = requests.map { DisasterRequestAnnotation(request: $0) }
        return region(for: annotations, padding: padding)
    }

    /// 計算適合顯示志工的地圖區域
    static func regionForVolunteers(_ volunteers: [Volunteer], padding: Double = 0.01) -> MKCoordinateRegion {
        let annotations = volunteers.map { VolunteerAnnotation(volunteer: $0) }
        return region(for: annotations, padding: padding)
    }
}