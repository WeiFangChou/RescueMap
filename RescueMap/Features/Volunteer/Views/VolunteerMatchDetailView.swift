//
//  VolunteerMatchDetailView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import MessageUI
import Combine

// MARK: - 志工媒合詳細視圖
struct VolunteerMatchDetailView: View {
    let match: VolunteerMatch
    let disasterRequest: DisasterRequest
    @Environment(\.dismiss) private var dismiss
    @State private var showingContactOptions = false
    @State private var showingMessageComposer = false
    @State private var showingCallConfirmation = false

    private var canViewContactInfo: Bool {
        guard let deviceId = DeviceManager.shared.deviceId else { return false }
        return deviceId == disasterRequest.creatorDeviceId
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 志工基本資訊
                    VolunteerBasicInfoCard(volunteer: match.volunteer)

                    // 媒合分析
                    MatchAnalysisCard(match: match)

                    // 技能詳情
                    SkillDetailsCard(volunteer: match.volunteer, requiredSkills: disasterRequest.requiredSkills)

                    // 位置和距離資訊
                    LocationInfoCard(match: match, disasterRequest: disasterRequest)

                    // 聯絡選項（僅限災害要求創建者）
                    if canViewContactInfo {
                        ContactOptionsCard(
                            volunteer: match.volunteer,
                            onCall: { showingCallConfirmation = true },
                            onMessage: { showingMessageComposer = true }
                        )
                    } else {
                        PrivacyNoticeCard()
                    }

                    // 動作按鈕
                    ActionButtonsSection(
                        match: match,
                        disasterRequest: disasterRequest,
                        canContact: canViewContactInfo,
                        onContactPressed: { showingContactOptions = true }
                    )
                }
                .padding()
            }
            .navigationTitle("志工詳情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .actionSheet(isPresented: $showingContactOptions) {
                contactActionSheet()
            }
            .alert("確認撥號", isPresented: $showingCallConfirmation) {
                Button("撥號") {
                    makePhoneCall()
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("即將撥打電話給 \(match.volunteer.name)")
            }
            .sheet(isPresented: $showingMessageComposer) {
                MessageComposerView(volunteer: match.volunteer, disasterRequest: disasterRequest)
            }
        }
    }

    private func contactActionSheet() -> ActionSheet {
        var buttons: [ActionSheet.Button] = []

        if canViewContactInfo {
            buttons.append(.default(Text("撥打電話")) {
                showingCallConfirmation = true
            })

            buttons.append(.default(Text("發送訊息")) {
                showingMessageComposer = true
            })
        }

        buttons.append(.cancel())

        return ActionSheet(
            title: Text("聯絡 \(match.volunteer.name)"),
            message: Text("選擇聯絡方式"),
            buttons: buttons
        )
    }

    private func makePhoneCall() {
        guard canViewContactInfo else { return }

        if let phoneURL = URL(string: "tel://\(match.volunteer.phone)") {
            if UIApplication.shared.canOpenURL(phoneURL) {
                UIApplication.shared.open(phoneURL)
            }
        }
    }
}

// MARK: - 志工基本資訊卡片
struct VolunteerBasicInfoCard: View {
    let volunteer: Volunteer

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                // 頭像（使用系統圖標）
                Image(systemName: "person.circle.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.blue)

                VStack(alignment: .leading, spacing: 4) {
                    Text(volunteer.name)
                        .font(.title2)
                        .fontWeight(.semibold)

                    HStack {
                        ForEach(0..<Int(volunteer.rating), id: \.self) { _ in
                            Image(systemName: "star.fill")
                                .foregroundColor(.yellow)
                                .font(.subheadline)
                        }
                        ForEach(Int(volunteer.rating)..<5, id: \.self) { _ in
                            Image(systemName: "star")
                                .foregroundColor(.gray)
                                .font(.subheadline)
                        }
                        Text("(\(String(format: "%.1f", volunteer.rating)))")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    Text("\(volunteer.completedTasks) 次任務完成")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    StatusIndicator(
                        isActive: volunteer.isActive,
                        isAvailable: volunteer.isAvailable
                    )

                    Text(volunteer.joinedDate, style: .date)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if !volunteer.bio.isEmpty {
                Text(volunteer.bio)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - 媒合分析卡片
struct MatchAnalysisCard: View {
    let match: VolunteerMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("媒合分析")
                .font(.headline)
                .fontWeight(.semibold)

            VStack(spacing: 12) {
                AnalysisRow(
                    icon: "target",
                    title: "匹配度",
                    value: match.scorePercentage,
                    color: Color(match.confidenceLevel.color)
                )

                AnalysisRow(
                    icon: "location",
                    title: "距離",
                    value: match.formattedDistance,
                    color: .blue
                )

                AnalysisRow(
                    icon: "clock",
                    title: "預估到達時間",
                    value: match.formattedArrivalTime,
                    color: .orange
                )

                AnalysisRow(
                    icon: "checkmark.seal",
                    title: "信心等級",
                    value: match.confidenceLevel.description,
                    color: Color(match.confidenceLevel.color)
                )
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - 分析行視圖
struct AnalysisRow: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 20)

            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(color)
        }
    }
}

// MARK: - 技能詳情卡片
struct SkillDetailsCard: View {
    let volunteer: Volunteer
    let requiredSkills: [VolunteerSkill.SkillCategory]

    private var matchedSkills: [VolunteerSkill] {
        volunteer.skills.filter { skill in
            requiredSkills.contains(skill.category)
        }
    }

    private var otherSkills: [VolunteerSkill] {
        volunteer.skills.filter { skill in
            !requiredSkills.contains(skill.category)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("技能詳情")
                .font(.headline)
                .fontWeight(.semibold)

            if !matchedSkills.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("匹配的技能")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.green)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(matchedSkills, id: \.id) { skill in
                            SkillDetailBadge(skill: skill, isMatched: true)
                        }
                    }
                }
            }

            if !otherSkills.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("其他技能")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(otherSkills, id: \.id) { skill in
                            SkillDetailBadge(skill: skill, isMatched: false)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - 技能詳細徽章
struct SkillDetailBadge: View {
    let skill: VolunteerSkill
    let isMatched: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: skill.category.icon)
                    .foregroundColor(isMatched ? .green : .blue)
                    .font(.caption)

                Text(skill.category.rawValue)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isMatched ? .green : .blue)

                Spacer()
            }

            Text(skill.name)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(2)

            HStack {
                Text("經驗: \(skill.experienceYears)年")
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Spacer()

                if skill.isCertified {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(.blue)
                        .font(.caption2)
                }
            }
        }
        .padding(8)
        .background(isMatched ? Color.green.opacity(0.1) : Color.blue.opacity(0.1))
        .cornerRadius(8)
    }
}

// MARK: - 位置資訊卡片
struct LocationInfoCard: View {
    let match: VolunteerMatch
    let disasterRequest: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("位置資訊")
                .font(.headline)
                .fontWeight(.semibold)

            VStack(spacing: 12) {
                LocationRow(
                    icon: "exclamationmark.triangle.fill",
                    title: "災害位置",
                    address: disasterRequest.location.displayAddress,
                    color: .red
                )

                LocationRow(
                    icon: "person.fill",
                    title: "志工位置",
                    address: match.volunteer.publicInfo.generalLocation,
                    color: .blue
                )

                HStack {
                    Image(systemName: "arrow.right")
                        .foregroundColor(.green)
                        .frame(width: 20)

                    Text("預估距離")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()

                    Text(match.formattedDistance)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - 位置行視圖
struct LocationRow: View {
    let icon: String
    let title: String
    let address: String
    let color: Color

    var body: some View {
        HStack(alignment: .top) {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text(address)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }

            Spacer()
        }
    }
}

// MARK: - 聯絡選項卡片
struct ContactOptionsCard: View {
    let volunteer: Volunteer
    let onCall: () -> Void
    let onMessage: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("聯絡資訊")
                .font(.headline)
                .fontWeight(.semibold)

            VStack(spacing: 12) {
                ContactInfoRow(
                    icon: "phone.fill",
                    title: "電話",
                    value: volunteer.phone,
                    action: onCall
                )

                ContactInfoRow(
                    icon: "envelope.fill",
                    title: "電子郵件",
                    value: volunteer.email,
                    action: onMessage
                )
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - 聯絡資訊行
struct ContactInfoRow: View {
    let icon: String
    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(value)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }

            Spacer()

            Button("聯絡") {
                action()
            }
            .font(.caption)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.blue)
            .cornerRadius(6)
        }
    }
}

// MARK: - 隱私提示卡片
struct PrivacyNoticeCard: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "lock.shield")
                .font(.title2)
                .foregroundColor(.orange)

            Text("隱私保護")
                .font(.subheadline)
                .fontWeight(.medium)

            Text("志工的詳細聯絡資訊僅對災害要求的創建者可見")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(Color.orange.opacity(0.1))
        .cornerRadius(12)
    }
}

// MARK: - 動作按鈕區域
struct ActionButtonsSection: View {
    let match: VolunteerMatch
    let disasterRequest: DisasterRequest
    let canContact: Bool
    let onContactPressed: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            if canContact {
                Button("聯絡這位志工") {
                    onContactPressed()
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue)
                .cornerRadius(10)

                Button("發送媒合邀請") {
                    sendMatchInvitation()
                }
                .font(.subheadline)
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(10)
            } else {
                Button("申請查看聯絡資訊") {
                    requestContactPermission()
                }
                .font(.subheadline)
                .foregroundColor(.orange)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(10)
            }
        }
    }

    private func sendMatchInvitation() {
        debugPrint("📧 發送媒合邀請給志工: \(match.volunteer.name)")
        // TODO: 實現媒合邀請功能
    }

    private func requestContactPermission() {
        debugPrint("🔐 申請查看聯絡資訊")
        // TODO: 實現權限申請功能
    }
}

// MARK: - 狀態指示器
struct StatusIndicator: View {
    let isActive: Bool
    let isAvailable: Bool

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isActive ? Color.green : Color.gray)
                .frame(width: 8, height: 8)

            Text(isAvailable ? "可用" : "忙碌")
                .font(.caption)
                .foregroundColor(isAvailable ? .green : .orange)
        }
    }
}

// MARK: - 訊息編輯器視圖
struct MessageComposerView: View {
    let volunteer: Volunteer
    let disasterRequest: DisasterRequest
    @Environment(\.dismiss) private var dismiss
    @State private var messageText = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("發送訊息給 \(volunteer.name)")
                    .font(.headline)
                    .padding()

                TextEditor(text: $messageText)
                    .frame(minHeight: 200)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
                    .padding(.horizontal)

                Spacer()
            }
            .navigationTitle("發送訊息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("發送") {
                        sendMessage()
                    }
                    .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .onAppear {
            setupDefaultMessage()
        }
    }

    private func setupDefaultMessage() {
        messageText = """
        您好 \(volunteer.name)，

        我是 \(disasterRequest.title) 救災要求的發布者。

        災害地點：\(disasterRequest.location.displayAddress)
        優先級：\(disasterRequest.priority.rawValue)

        希望您能協助這次的救災工作。如果您有任何問題，請隨時與我聯絡。

        謝謝！
        """
    }

    private func sendMessage() {
        debugPrint("📩 發送訊息給 \(volunteer.name): \(messageText)")
        // TODO: 實現發送訊息功能
        dismiss()
    }
}

#Preview {
    VolunteerMatchDetailView(
        match: VolunteerMatch(
            volunteer: Volunteer.sampleData[0],
            score: 0.85,
            distance: 2500,
            skillMatches: [.medical, .rescue],
            estimatedArrivalTime: 1800,
            confidenceLevel: .good
        ),
        disasterRequest: DisasterRequest.sampleData[0]
    )
}
