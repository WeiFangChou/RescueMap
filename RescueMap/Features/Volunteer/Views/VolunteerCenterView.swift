//
//  VolunteerCenterView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI

struct VolunteerCenterView: View {
    @StateObject private var volunteerManager = VolunteerManager.shared
    @State private var selectedTab = 0
    @State private var showingAddVolunteer = false
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            VStack {
                // Tab Selector
                Picker("選項", selection: $selectedTab) {
                    Text("志工清單").tag(0)
                    Text("技能分類").tag(1)
                    Text("統計資料").tag(2)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()

                // Content based on selected tab
                switch selectedTab {
                case 0:
                    VolunteerListView(volunteers: filteredVolunteers, searchText: $searchText)
                case 1:
                    VolunteerSkillsView(volunteers: volunteerManager.volunteers)
                case 2:
                    VolunteerStatsView(volunteers: volunteerManager.volunteers)
                default:
                    VolunteerListView(volunteers: filteredVolunteers, searchText: $searchText)
                }
            }
            .navigationTitle("志工中心")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingAddVolunteer = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddVolunteer) {
                AddVolunteerView()
            }
        }
    }

    private var filteredVolunteers: [Volunteer] {
        if searchText.isEmpty {
            return volunteerManager.volunteers
        } else {
            return volunteerManager.volunteers.filter { volunteer in
                volunteer.name.localizedCaseInsensitiveContains(searchText) ||
                volunteer.location.localizedCaseInsensitiveContains(searchText) ||
                volunteer.skills.contains { skill in
                    skill.name.localizedCaseInsensitiveContains(searchText)
                }
            }
        }
    }
}

// MARK: - Volunteer List View
struct VolunteerListView: View {
    let volunteers: [Volunteer]
    @Binding var searchText: String
    @State private var selectedVolunteer: Volunteer?

    var body: some View {
        VStack {
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)
                TextField("搜尋志工姓名、地區或技能", text: $searchText)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
            .padding(.horizontal)

            // Volunteer List
            List {
                ForEach(volunteers) { volunteer in
                    VolunteerRowView(volunteer: volunteer)
                        .onTapGesture {
                            selectedVolunteer = volunteer
                        }
                }
            }
            .listStyle(PlainListStyle())
        }
        .sheet(item: $selectedVolunteer) { volunteer in
            VolunteerDetailView(volunteer: volunteer)
        }
    }
}

// MARK: - Volunteer Row View
struct VolunteerRowView: View {
    let volunteer: Volunteer

    var body: some View {
        HStack {
            // Status Indicator
            Circle()
                .fill(volunteer.isActive ? Color.green : Color.gray)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 4) {
                // Name and Location
                HStack {
                    Text(volunteer.name)
                        .font(.headline)
                        .foregroundColor(volunteer.isActive ? .primary : .secondary)

                    Spacer()

                    Text(volunteer.location)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Contact Info
                HStack {
                    Image(systemName: "phone.fill")
                        .foregroundColor(.blue)
                        .font(.caption)
                    Text(volunteer.phone)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    Text(formatDate(volunteer.registrationDate))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Skills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(volunteer.skills.prefix(3)) { skill in
                            HStack(spacing: 4) {
                                Image(systemName: skill.category.icon)
                                    .font(.caption2)
                                Text(skill.name)
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .cornerRadius(8)
                        }

                        if volunteer.skills.count > 3 {
                            Text("+\(volunteer.skills.count - 3) 項")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(8)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Skills View
struct VolunteerSkillsView: View {
    let volunteers: [Volunteer]

    private var skillCategories: [VolunteerSkill.SkillCategory: [Volunteer]] {
        var categories: [VolunteerSkill.SkillCategory: [Volunteer]] = [:]

        for category in VolunteerSkill.SkillCategory.allCases {
            categories[category] = volunteers.filter { volunteer in
                volunteer.skills.contains { skill in
                    skill.category == category
                }
            }
        }

        return categories
    }

    var body: some View {
        List {
            ForEach(VolunteerSkill.SkillCategory.allCases, id: \.self) { category in
                if let categoryVolunteers = skillCategories[category], !categoryVolunteers.isEmpty {
                    Section {
                        ForEach(categoryVolunteers) { volunteer in
                            VolunteerSkillRowView(volunteer: volunteer, category: category)
                        }
                    } header: {
                        HStack {
                            Image(systemName: category.icon)
                                .foregroundColor(.blue)
                            Text(category.rawValue)
                                .font(.headline)
                            Spacer()
                            Text("\(categoryVolunteers.count) 人")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }
}

struct VolunteerSkillRowView: View {
    let volunteer: Volunteer
    let category: VolunteerSkill.SkillCategory

    private var relevantSkills: [VolunteerSkill] {
        volunteer.skills.filter { $0.category == category }
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(volunteer.name)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(volunteer.location)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing) {
                ForEach(relevantSkills) { skill in
                    Text(skill.name)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(4)
                }
            }
        }
    }
}

// MARK: - Stats View
struct VolunteerStatsView: View {
    let volunteers: [Volunteer]

    private var stats: VolunteerStats {
        VolunteerStats(volunteers: volunteers)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                // Overall Stats
                StatsCardView(title: "總志工數", value: "\(stats.totalVolunteers)", icon: "person.3.fill", color: .blue)

                StatsCardView(title: "活躍志工", value: "\(stats.activeVolunteers)", icon: "checkmark.circle.fill", color: .green)

                StatsCardView(title: "平均註冊天數", value: "\(stats.averageRegistrationDays)", icon: "calendar.circle.fill", color: .orange)

                // Skills Distribution
                VStack(alignment: .leading, spacing: 12) {
                    Text("技能分布")
                        .font(.headline)
                        .padding(.horizontal)

                    ForEach(stats.skillDistribution.sorted(by: { $0.value > $1.value }), id: \.key) { category, count in
                        HStack {
                            Image(systemName: category.icon)
                                .foregroundColor(.blue)
                                .frame(width: 20)

                            Text(category.rawValue)
                                .font(.subheadline)

                            Spacer()

                            Text("\(count) 人")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            // Progress bar
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.gray.opacity(0.2))
                                        .frame(height: 8)

                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.blue)
                                        .frame(width: geometry.size.width * CGFloat(count) / CGFloat(stats.totalVolunteers), height: 8)
                                }
                            }
                            .frame(width: 60, height: 8)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }
}

struct StatsCardView: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 40)

            VStack(alignment: .leading) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)
            }

            Spacer()
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
    }
}

struct VolunteerStats {
    let totalVolunteers: Int
    let activeVolunteers: Int
    let averageRegistrationDays: Int
    let skillDistribution: [VolunteerSkill.SkillCategory: Int]

    init(volunteers: [Volunteer]) {
        self.totalVolunteers = volunteers.count
        self.activeVolunteers = volunteers.filter(\.isActive).count

        let totalDays = volunteers.map { Calendar.current.dateComponents([.day], from: $0.registrationDate, to: Date()).day ?? 0 }.reduce(0, +)
        self.averageRegistrationDays = volunteers.isEmpty ? 0 : totalDays / volunteers.count

        var distribution: [VolunteerSkill.SkillCategory: Int] = [:]
        for category in VolunteerSkill.SkillCategory.allCases {
            distribution[category] = volunteers.filter { volunteer in
                volunteer.skills.contains { $0.category == category }
            }.count
        }
        self.skillDistribution = distribution
    }
}

#Preview {
    VolunteerCenterView()
}