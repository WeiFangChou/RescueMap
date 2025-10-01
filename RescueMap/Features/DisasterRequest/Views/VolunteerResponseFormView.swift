//
//  VolunteerResponseFormView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI

struct VolunteerResponseFormView: View {
    let request: DisasterRequest
    @Binding var volunteerName: String
    @Binding var volunteerPhone: String
    @Binding var volunteerEmail: String
    @Binding var volunteerMessage: String
    @Binding var selectedSkills: Set<String>
    let isLoading: Bool
    let onSubmit: () -> Void
    let onDismiss: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("回應救災要求")
                            .font(.headline)
                        Text(request.title)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Section(header: Text("聯絡資訊")) {
                    TextField("姓名 *", text: $volunteerName)
                        .textContentType(.name)

                    TextField("電話", text: $volunteerPhone)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)

                    TextField("電子郵件", text: $volunteerEmail)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)

                    Text("請至少提供電話或電子郵件其中一項")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section(header: Text("您的技能")) {
                    ForEach(VolunteerSkill.SkillCategory.allCases, id: \.self) { category in
                        HStack {
                            Image(systemName: selectedSkills.contains(category.rawValue) ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(selectedSkills.contains(category.rawValue) ? .blue : .gray)
                            Text(category.rawValue)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if selectedSkills.contains(category.rawValue) {
                                selectedSkills.remove(category.rawValue)
                            } else {
                                selectedSkills.insert(category.rawValue)
                            }
                        }
                    }
                }

                Section(header: Text("附加訊息（選填）")) {
                    TextEditor(text: $volunteerMessage)
                        .frame(minHeight: 100)
                        .overlay(
                            Group {
                                if volunteerMessage.isEmpty {
                                    Text("請輸入您想告訴求助者的訊息...")
                                        .foregroundColor(.gray.opacity(0.5))
                                        .allowsHitTesting(false)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 8)
                                }
                            },
                            alignment: .topLeading
                        )
                }
            }
            .navigationTitle("志工回應")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        onDismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle())
                            .scaleEffect(0.8)
                    } else {
                        Button("提交") {
                            onSubmit()
                        }
                        .fontWeight(.medium)
                        .disabled(volunteerName.isEmpty || (volunteerPhone.isEmpty && volunteerEmail.isEmpty))
                    }
                }
            }
        }
    }
}

// MARK: - Preview
struct VolunteerResponseFormView_Previews: PreviewProvider {
    static var previews: some View {
        VolunteerResponseFormView(
            request: DisasterRequest.sampleData[0],
            volunteerName: .constant(""),
            volunteerPhone: .constant(""),
            volunteerEmail: .constant(""),
            volunteerMessage: .constant(""),
            selectedSkills: .constant([]),
            isLoading: false,
            onSubmit: {},
            onDismiss: {}
        )
    }
}