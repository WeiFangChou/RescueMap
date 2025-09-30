//
//  AddVolunteerView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI

struct AddVolunteerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var volunteerManager = VolunteerManager.shared

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var location = ""
    @State private var notes = ""
    @State private var selectedSkills: Set<VolunteerSkill> = []
    @State private var emergencyContactName = ""
    @State private var emergencyContactPhone = ""
    @State private var emergencyContactRelationship = ""

    @State private var showingSkillPicker = false

    var body: some View {
        NavigationStack {
            Form {
                Section("基本資料") {
                    TextField("姓名", text: $name)
                    TextField("電話", text: $phone)
                        .keyboardType(.phonePad)
                    TextField("電子郵件", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                    TextField("居住地區", text: $location)
                }

                Section("專業技能") {
                    Button {
                        showingSkillPicker = true
                    } label: {
                        HStack {
                            Text("選擇技能")
                            Spacer()
                            Text("\(selectedSkills.count) 項已選")
                                .foregroundColor(.secondary)
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                    }

                    if !selectedSkills.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(Array(selectedSkills)) { skill in
                                    HStack {
                                        Image(systemName: skill.category.icon)
                                            .font(.caption)
                                        Text(skill.name)
                                            .font(.caption)
                                        Button {
                                            selectedSkills.remove(skill)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.blue.opacity(0.1))
                                    .foregroundColor(.blue)
                                    .cornerRadius(8)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }

                Section("緊急聯絡人") {
                    TextField("姓名", text: $emergencyContactName)
                    TextField("電話", text: $emergencyContactPhone)
                        .keyboardType(.phonePad)
                    TextField("關係", text: $emergencyContactRelationship)
                        .placeholder(when: emergencyContactRelationship.isEmpty) {
                            Text("例：配偶、家長、朋友")
                                .foregroundColor(.gray)
                        }
                }

                Section("備註") {
                    TextField("其他說明或特殊需求", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("新增志工")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("儲存") {
                        saveVolunteer()
                    }
                    .disabled(!isFormValid)
                }
            }
            .sheet(isPresented: $showingSkillPicker) {
                SkillPickerView(selectedSkills: $selectedSkills)
            }
        }
    }

    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func saveVolunteer() {
        let emergencyContact = EmergencyContact(
            name: emergencyContactName,
            phone: emergencyContactPhone,
            relationship: emergencyContactRelationship
        )

        let volunteer = Volunteer(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            phone: phone.trimmingCharacters(in: .whitespacesAndNewlines),
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            skills: Array(selectedSkills),
            location: location.trimmingCharacters(in: .whitespacesAndNewlines),
            emergencyContact: emergencyContact,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        volunteerManager.addVolunteer(volunteer)
        dismiss()
    }
}

struct SkillPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedSkills: Set<VolunteerSkill>

    private let skillsByCategory: [VolunteerSkill.SkillCategory: [VolunteerSkill]] = {
        var categories: [VolunteerSkill.SkillCategory: [VolunteerSkill]] = [:]
        for skill in VolunteerSkill.allSkills {
            if categories[skill.category] == nil {
                categories[skill.category] = []
            }
            categories[skill.category]?.append(skill)
        }
        return categories
    }()

    var body: some View {
        NavigationStack {
            List {
                ForEach(VolunteerSkill.SkillCategory.allCases, id: \.self) { category in
                    if let skills = skillsByCategory[category] {
                        Section {
                            ForEach(skills) { skill in
                                HStack {
                                    Image(systemName: category.icon)
                                        .foregroundColor(.blue)
                                        .frame(width: 20)

                                    Text(skill.name)

                                    Spacer()

                                    if selectedSkills.contains(skill) {
                                        Image(systemName: "checkmark")
                                            .foregroundColor(.blue)
                                    }
                                }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if selectedSkills.contains(skill) {
                                        selectedSkills.remove(skill)
                                    } else {
                                        selectedSkills.insert(skill)
                                    }
                                }
                            }
                        } header: {
                            Text(category.rawValue)
                        }
                    }
                }
            }
            .navigationTitle("選擇技能")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct VolunteerDetailView: View {
    let volunteer: Volunteer
    @Environment(\.dismiss) private var dismiss
    @StateObject private var volunteerManager = VolunteerManager.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    VStack {
                        Circle()
                            .fill(volunteer.isActive ? Color.green : Color.gray)
                            .frame(width: 80, height: 80)
                            .overlay(
                                Text(String(volunteer.name.prefix(1)))
                                    .font(.title)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            )

                        Text(volunteer.name)
                            .font(.title2)
                            .fontWeight(.bold)

                        Text(volunteer.isActive ? "活躍志工" : "停用")
                            .font(.caption)
                            .foregroundColor(volunteer.isActive ? .green : .gray)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(volunteer.isActive ? Color.green.opacity(0.1) : Color.gray.opacity(0.1))
                            .cornerRadius(8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()

                    // Contact Info
                    DetailSectionView(title: "聯絡資訊", icon: "person.fill") {
                        DetailRowView(label: "電話", value: volunteer.phone, icon: "phone.fill")
                        if !volunteer.email.isEmpty {
                            DetailRowView(label: "電子郵件", value: volunteer.email, icon: "envelope.fill")
                        }
                        if !volunteer.location.isEmpty {
                            DetailRowView(label: "地區", value: volunteer.location, icon: "location.fill")
                        }
                    }

                    // Skills
                    if !volunteer.skills.isEmpty {
                        DetailSectionView(title: "專業技能", icon: "star.fill") {
                            LazyVGrid(columns: [
                                GridItem(.flexible()),
                                GridItem(.flexible())
                            ], spacing: 8) {
                                ForEach(volunteer.skills) { skill in
                                    HStack {
                                        Image(systemName: skill.category.icon)
                                            .font(.caption)
                                        Text(skill.name)
                                            .font(.caption)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.blue.opacity(0.1))
                                    .foregroundColor(.blue)
                                    .cornerRadius(8)
                                }
                            }
                        }
                    }

                    // Emergency Contact
                    if !volunteer.emergencyContact.name.isEmpty {
                        DetailSectionView(title: "緊急聯絡人", icon: "phone.badge.plus.fill") {
                            DetailRowView(label: "姓名", value: volunteer.emergencyContact.name, icon: "person.fill")
                            DetailRowView(label: "電話", value: volunteer.emergencyContact.phone, icon: "phone.fill")
                            if !volunteer.emergencyContact.relationship.isEmpty {
                                DetailRowView(label: "關係", value: volunteer.emergencyContact.relationship, icon: "heart.fill")
                            }
                        }
                    }

                    // Registration Info
                    DetailSectionView(title: "註冊資訊", icon: "calendar.badge.plus") {
                        DetailRowView(label: "註冊日期", value: formatDate(volunteer.registrationDate), icon: "calendar.fill")
                        let days = Calendar.current.dateComponents([.day], from: volunteer.registrationDate, to: Date()).day ?? 0
                        DetailRowView(label: "服務天數", value: "\(days) 天", icon: "clock.fill")
                    }

                    // Notes
                    if !volunteer.notes.isEmpty {
                        DetailSectionView(title: "備註", icon: "note.text") {
                            Text(volunteer.notes)
                                .font(.body)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("志工詳情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

struct DetailSectionView<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(.blue)
                Text(title)
                    .font(.headline)
            }

            content
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct DetailRowView: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
        }
    }
}

// Helper extension for placeholder text
extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content) -> some View {

        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}

#Preview {
    AddVolunteerView()
}