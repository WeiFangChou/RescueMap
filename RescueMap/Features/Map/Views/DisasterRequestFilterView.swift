//
//  DisasterRequestFilterView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI

// MARK: - Disaster Request Filter View
struct DisasterRequestFilterView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "救災要求篩選", icon: "exclamationmark.triangle.fill")

            // Priority Filter
            VStack(alignment: .leading, spacing: 8) {
                Text("優先級")
                    .font(.subheadline)
                    .fontWeight(.medium)

                PriorityFilterPicker()
            }

            // Status Filter
            VStack(alignment: .leading, spacing: 8) {
                Text("狀態")
                    .font(.subheadline)
                    .fontWeight(.medium)

                StatusFilterPicker()
            }

            // Skills Filter
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("所需技能")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Spacer()

                    if !filterManager.selectedSkills.isEmpty {
                        Button("清除") {
                            filterManager.selectedSkills.removeAll()
                        }
                        .font(.caption)
                        .foregroundColor(.red)
                    }
                }

                SkillsFilterGrid()
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Priority Filter Picker
struct PriorityFilterPicker: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        let priorities: [RequestPriority?] = [nil] + RequestPriority.allCases.map { $0 as RequestPriority? }

        HStack(spacing: 8) {
            ForEach(priorities, id: \.self) { priority in
                let isSelected = filterManager.selectedPriority == priority
                let bgColor: Color = {
                    if isSelected {
                        if let color = priority?.color {
                            return Color(color)
                        } else {
                            return .blue
                        }
                    } else {
                        return Color(.systemGray5)
                    }
                }()
                
                Button {
                    filterManager.setPriorityFilter(priority)
                } label: {
                    HStack(spacing: 4) {
                        if let priority = priority {
                            Image(systemName: priority.icon)
                                .font(.caption2)
                            Text(priority.rawValue)
                                .font(.caption2)
                        } else {
                            Text("全部")
                                .font(.caption2)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(bgColor)
                    .foregroundColor(isSelected ? .white : .primary)
                    .cornerRadius(6)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
}

// MARK: - Status Filter Picker
struct StatusFilterPicker: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        let statusOptions: [RequestStatus?] = [nil] + RequestStatus.allCases.map { $0 as RequestStatus? }

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(statusOptions, id: \.self) { status in
                    let isSelected = filterManager.selectedStatus == status
                    let bgColor: Color = {
                        if isSelected {
                            if let color = status?.color {
                                return Color(color)
                            } else {
                                return .blue
                            }
                        } else {
                            return Color(.systemGray5)
                        }
                    }()
                    Button {
                        filterManager.setStatusFilter(status)
                    } label: {
                        HStack(spacing: 4) {
                            if let status = status {
                                Image(systemName: status.icon)
                                    .font(.caption2)
                                Text(status.rawValue)
                                    .font(.caption2)
                            } else {
                                Text("全部")
                                    .font(.caption2)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(bgColor)
                        .foregroundColor(isSelected ? .white : .primary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 1)
        }
    }
}

// MARK: - Skills Filter Grid
struct SkillsFilterGrid: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(VolunteerSkill.SkillCategory.allCases, id: \.self) { skill in
                SkillFilterButton(skill: skill)
            }
        }
    }
}

// MARK: - Skill Filter Button
struct SkillFilterButton: View {
    let skill: VolunteerSkill.SkillCategory
    @ObservedObject private var filterManager = MapFilterManager.shared

    private var isSelected: Bool {
        filterManager.selectedSkills.contains(skill)
    }

    var body: some View {
        Button {
            filterManager.toggleSkillFilter(skill)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: skill.icon)
                    .font(.caption)
                    .foregroundColor(isSelected ? .white : .blue)

                Text(skill.rawValue)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(height: 45)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.blue : Color(.systemGray5))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.blue, lineWidth: isSelected ? 0 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Helper Views
struct SectionHeaderView: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(.blue)
            Text(title)
                .font(.headline)
                .fontWeight(.semibold)
        }
    }
}

#Preview {
    DisasterRequestFilterView()
}
