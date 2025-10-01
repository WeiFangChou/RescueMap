//
//  MapFilterManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation
import SwiftUI
import Combine
import MapKit

// MARK: - Filter Manager
@MainActor
class MapFilterManager: ObservableObject {
    static let shared = MapFilterManager()

    // MARK: - Filter States
    @Published var searchText: String = ""
    @Published var selectedCategories: Set<AnnotationCategory> = Set(AnnotationCategory.allCases)
    @Published var showAnnotations: Bool = true
    @Published var showPolygons: Bool = true
    @Published var showPolylines: Bool = true
    @Published var isFilterPanelExpanded: Bool = false

    // MARK: - Filter Results
    @Published var filteredAnnotationsCount: Int = 0
    @Published var totalAnnotationsCount: Int = 0

    // MARK: - Disaster Request Filters
    @Published var selectedPriority: RequestPriority?
    @Published var selectedStatus: RequestStatus?
    @Published var selectedSkills: Set<VolunteerSkill.SkillCategory> = []
    @Published var showVolunteers: Bool = true
    @Published var showDisasterRequests: Bool = true

    private init() {}

    // MARK: - Filter Logic
    func filterAnnotations(_ annotations: [KMLPlacemarkAnnotation]) -> [KMLPlacemarkAnnotation] {
        var filtered = annotations

        // 如果不顯示註解，返回空陣列
        guard showAnnotations else {
            updateFilterCounts(filtered: [], total: annotations)
            return []
        }

        // 按分類過濾
        filtered = filtered.filter { annotation in
            selectedCategories.contains(annotation.category)
        }

        // 按搜尋文字過濾
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let searchTerms = searchText.lowercased()
            filtered = filtered.filter { annotation in
                let title = annotation.title?.lowercased() ?? ""
                let subtitle = annotation.subtitle?.lowercased() ?? ""
                let description = annotation.descriptionText?.lowercased() ?? ""
                let category = annotation.category.rawValue.lowercased()

                return title.contains(searchTerms) ||
                       subtitle.contains(searchTerms) ||
                       description.contains(searchTerms) ||
                       category.contains(searchTerms) ||
                       annotation.tags.contains { $0.lowercased().contains(searchTerms) }
            }
        }

        updateFilterCounts(filtered: filtered, total: annotations)
        return filtered
    }

    // MARK: - Filter Actions
    func toggleCategory(_ category: AnnotationCategory) {
        if selectedCategories.contains(category) {
            selectedCategories.remove(category)
        } else {
            selectedCategories.insert(category)
        }
    }

    func selectAllCategories() {
        selectedCategories = Set(AnnotationCategory.allCases)
    }

    func deselectAllCategories() {
        selectedCategories.removeAll()
    }

    func clearSearchText() {
        searchText = ""
    }

    func resetAllFilters() {
        searchText = ""
        selectedCategories = Set(AnnotationCategory.allCases)
        showAnnotations = true
        showPolygons = true
        showPolylines = true
        resetDisasterRequestFilters()
    }

    // MARK: - Disaster Request Filter Methods

    /// 重置災害要求篩選
    func resetDisasterRequestFilters() {
        selectedPriority = nil
        selectedStatus = nil
        selectedSkills.removeAll()
    }

    /// 設置優先級篩選
    func setPriorityFilter(_ priority: RequestPriority?) {
        selectedPriority = priority
    }

    /// 設置狀態篩選
    func setStatusFilter(_ status: RequestStatus?) {
        selectedStatus = status
    }

    /// 切換技能篩選
    func toggleSkillFilter(_ skill: VolunteerSkill.SkillCategory) {
        if selectedSkills.contains(skill) {
            selectedSkills.remove(skill)
        } else {
            selectedSkills.insert(skill)
        }
    }

    /// 切換志工顯示
    func toggleVolunteersDisplay() {
        showVolunteers.toggle()
    }

    /// 切換災害要求顯示
    func toggleDisasterRequestsDisplay() {
        showDisasterRequests.toggle()
    }

    func toggleFilterPanel() {
        isFilterPanelExpanded.toggle()
    }

    // MARK: - Helper Methods
    private func updateFilterCounts(filtered: [KMLPlacemarkAnnotation], total: [KMLPlacemarkAnnotation]) {
        Task { @MainActor in
            self.filteredAnnotationsCount = filtered.count
            self.totalAnnotationsCount = total.count
        }
    }

    // MARK: - Computed Properties
    var hasActiveFilters: Bool {
        return !searchText.isEmpty ||
               selectedCategories.count != AnnotationCategory.allCases.count ||
               !showAnnotations ||
               !showPolygons ||
               !showPolylines
    }

    var filterSummary: String {
        if !hasActiveFilters {
            return "顯示全部"
        }

        var summary: [String] = []

        if !searchText.isEmpty {
            summary.append("搜尋：\(searchText)")
        }

        if selectedCategories.count != AnnotationCategory.allCases.count {
            summary.append("分類：\(selectedCategories.count)/\(AnnotationCategory.allCases.count)")
        }

        var hiddenElements: [String] = []
        if !showAnnotations { hiddenElements.append("標記") }
        if !showPolygons { hiddenElements.append("區域") }
        if !showPolylines { hiddenElements.append("路線") }

        if !hiddenElements.isEmpty {
            summary.append("隱藏：\(hiddenElements.joined(separator: "、"))")
        }

        return summary.joined(separator: " | ")
    }

    // MARK: - Category Statistics
    func getCategoryCount(for category: AnnotationCategory, in annotations: [KMLPlacemarkAnnotation]) -> Int {
        return annotations.filter { $0.category == category }.count
    }

    func getCategoryStatistics(from annotations: [KMLPlacemarkAnnotation]) -> [AnnotationCategory: Int] {
        var stats: [AnnotationCategory: Int] = [:]
        for category in AnnotationCategory.allCases {
            stats[category] = getCategoryCount(for: category, in: annotations)
        }
        return stats
    }
}
