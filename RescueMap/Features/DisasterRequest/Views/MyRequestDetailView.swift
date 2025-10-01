//
//  MyRequestDetailView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import Combine

struct MyRequestDetailView: View {
    @State var request: DisasterRequest
    @StateObject private var requestManager = DisasterRequestManager.shared
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    @State private var showingStatusPicker = false
    @State private var volunteerResponses: [VolunteerResponse] = []
    @State private var isLoadingResponses = false
    @State private var showingContactInfo = false
    @State private var selectedVolunteer: Volunteer?
    @State private var showingShareSheet = false
    @State private var showingCompletionAlert = false
    @State private var isUpdatingStatus = false
    @State private var alertMessage = ""
    @State private var showingAlert = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header Section with Edit Controls
                MyRequestHeaderSection(
                    request: request,
                    showingEditSheet: $showingEditSheet,
                    showingStatusPicker: $showingStatusPicker
                )

                // Location Section
                LocationSection(request: request)

                // Volunteer Responses Section
                VolunteerResponsesSection(
                    request: request,
                    responses: volunteerResponses,
                    isLoading: isLoadingResponses,
                    showingContactInfo: $showingContactInfo,
                    selectedVolunteer: $selectedVolunteer
                )

                // Request Statistics
                RequestStatisticsSection(request: request)

                // Additional Info
                AdditionalInfoSection(request: request)

                // Action Buttons for Creator
                CreatorActionButtonsSection(
                    request: request,
                    showingDeleteAlert: $showingDeleteAlert,
                    isUpdatingStatus: isUpdatingStatus,
                    onMarkAsCompleted: { markAsCompleted() },
                    onShare: { shareRequest() },
                    onPromote: { promoteRequest() }
                )
            }
            .padding()
        }
        .navigationTitle("我的救災要求")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task {
                loadVolunteerResponses()
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            EditRequestView(request: $request)
        }
        .sheet(isPresented: $showingContactInfo) {
            if let volunteer = selectedVolunteer {
                VolunteerContactView(volunteer: volunteer, request: request)
            }
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareSheet(items: [createShareContent()])
        }
        .alert("確認完成", isPresented: $showingCompletionAlert) {
            Button("取消", role: .cancel) { }
            Button("確認") {
                confirmMarkAsCompleted()
            }
        } message: {
            Text("確定要將此救災要求標記為已完成嗎？此操作無法復原。")
        }
        .alert("通知", isPresented: $showingAlert) {
            Button("確定", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
        .confirmationDialog("選擇狀態", isPresented: $showingStatusPicker) {
            ForEach(RequestStatus.allCases, id: \.self) { status in
                Button(status.rawValue) {
                    updateRequestStatus(status)
                }
            }
            Button("取消", role: .cancel) { }
        }
        .alert("刪除確認", isPresented: $showingDeleteAlert) {
            Button("刪除", role: .destructive) {
                deleteRequest()
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("您確定要刪除這個救災要求嗎？此操作無法復原。")
        }
    }

    private func loadVolunteerResponses() {
        isLoadingResponses = true
        requestManager.getVolunteerResponses(for: request.id)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    isLoadingResponses = false
                    if case .failure(let error) = completion {
                        debugPrint("❌ 載入志工回應失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { responses in
                    volunteerResponses = responses
                    debugPrint("📥 載入到 \(responses.count) 個志工回應")
                }
            )
            .store(in: &requestManager.cancellables)
    }

    private func updateRequestStatus(_ status: RequestStatus) {
        guard let apiId = request.apiId else { return }
        requestManager.updateRequestStatus(requestId: apiId, status: status)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    if case .failure(let error) = completion {
                        debugPrint("❌ 更新狀態失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { updatedRequest in
                    request = updatedRequest
                    debugPrint("✅ 狀態更新成功: \(status.rawValue)")
                }
            )
            .store(in: &requestManager.cancellables)
    }

    private func deleteRequest() {
        guard let apiId = request.apiId else { return }
        requestManager.deleteRequest(requestId: apiId)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    if case .failure(let error) = completion {
                        debugPrint("❌ 刪除要求失敗: \(error.localizedDescription)")
                    } else {
                        debugPrint("✅ 刪除要求成功")
                        // Navigate back would be handled by the parent view
                    }
                },
                receiveValue: { _ in }
            )
            .store(in: &requestManager.cancellables)
    }

    private func confirmMarkAsCompleted() {
        guard !isUpdatingStatus else { return }

        isUpdatingStatus = true

        guard let apiId = request.apiId else {
            self.isUpdatingStatus = false
            self.alertMessage = "缺少API ID，無法更新狀態"
            self.showingAlert = true
            return
        }

        requestManager.updateRequestStatus(requestId: apiId, status: .completed)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    self.isUpdatingStatus = false
                    if case .failure(let error) = completion {
                        self.alertMessage = "更新狀態失敗: \(error.localizedDescription)"
                        self.showingAlert = true
                    }
                },
                receiveValue: { updatedRequest in
                    self.request = updatedRequest
                    self.alertMessage = "救災要求已成功標記為完成"
                    self.showingAlert = true
                    debugPrint("✅ 救災要求已標記為完成: \(updatedRequest.title)")
                }
            )
            .store(in: &requestManager.cancellables)
    }

    private func shareRequest() {
        debugPrint("📤 分享救災要求: \(request.title)")
        showingShareSheet = true
    }

    private func createShareContent() -> String {
        let statusText = "狀態：\(request.status.rawValue)"
        let volunteerText = "\(request.currentVolunteers)/\(request.maxVolunteers) 位志工"

        let shareContent = """
        🆘 我發布的救災要求

        📋 標題：\(request.title)
        📍 地點：\(request.location.displayAddress)
        🚨 優先級：\(request.priority.rawValue)
        📊 \(statusText)
        👥 志工：\(volunteerText)
        🔧 所需技能：\(request.requiredSkills.joined(separator: "、"))

        📝 描述：\(request.description)

        如果您有相關技能且能協助，請透過 RescueMap App 回應此要求。

        #救災 #志工 #社區互助 #RescueMap
        """
        return shareContent
    }

    private func markAsCompleted() {
        debugPrint("✅ 標記救災要求為已完成: \(request.title)")
        showingCompletionAlert = true
    }

    private func promoteRequest() {
        debugPrint("📢 提升救災要求曝光: \(request.title)")
        // TODO: Implement request promotion
    }
}

// MARK: - My Request Header Section
struct MyRequestHeaderSection: View {
    let request: DisasterRequest
    @Binding var showingEditSheet: Bool
    @Binding var showingStatusPicker: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Controls
            HStack {
                PriorityBadge(priority: request.priority)
                Spacer()

                Button {
                    showingStatusPicker = true
                } label: {
                    StatusBadge(status: request.status)
                }

                Button {
                    showingEditSheet = true
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .foregroundColor(.blue)
                        .font(.title3)
                }
            }

            // Title
            Text(request.title)
                .font(.title2)
                .fontWeight(.bold)

            // Times
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: "clock")
                        .foregroundColor(.secondary)
                    Text("發出時間：\(formatDate(request.createdAt ?? Date()))")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if let updatedAt = request.updatedAt, let createdAt = request.createdAt, updatedAt != createdAt {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                            .foregroundColor(.secondary)
                        Text("更新時間：\(formatDate(updatedAt))")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                HStack {
                    Image(systemName: request.contactMethod.icon)
                        .foregroundColor(.blue)
                    Text("聯絡方式：\(request.contactMethod.rawValue)")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                }
            }

            // Description
            Text(request.description)
                .font(.body)
                .padding(.top, 8)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Volunteer Responses Section
struct VolunteerResponsesSection: View {
    let request: DisasterRequest
    let responses: [VolunteerResponse]
    let isLoading: Bool
    @Binding var showingContactInfo: Bool
    @Binding var selectedVolunteer: Volunteer?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeaderView(title: "志工回應", icon: "person.2.fill")
                Spacer()
                if !responses.isEmpty {
                    Text("\(responses.count) 位志工回應")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if isLoading {
                LoadingView(message: "載入志工回應中...")
                    .frame(height: 100)
            } else if responses.isEmpty {
                EmptyStateView(
                    icon: "person.crop.circle.badge.questionmark",
                    title: "尚無志工回應",
                    message: "等待志工回應您的救災要求"
                )
                .frame(height: 120)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(responses) { response in
                        VolunteerResponseRow(
                            response: response,
                            showingContactInfo: $showingContactInfo,
                            selectedVolunteer: $selectedVolunteer
                        )
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct VolunteerResponseRow: View {
    let response: VolunteerResponse
    @Binding var showingContactInfo: Bool
    @Binding var selectedVolunteer: Volunteer?
    @StateObject private var volunteerManager = VolunteerManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(LinearGradient(
                        gradient: Gradient(colors: [.green, .blue]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 40, height: 40)
                    .overlay {
                        if let volunteer = volunteerManager.volunteers.first(where: { $0.id == response.volunteerId }) {
                            Text(String(volunteer.name.prefix(1)))
                                .font(.headline)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        } else {
                            Image(systemName: "person.fill")
                                .foregroundColor(.white)
                        }
                    }

                VStack(alignment: .leading, spacing: 2) {
                    if let volunteer = volunteerManager.volunteers.first(where: { $0.id == response.volunteerId }) {
                        Text(volunteer.name)
                            .font(.subheadline)
                            .fontWeight(.medium)

                        Text(volunteer.location)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("志工")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }

                    Text(formatTimeAgo(response.responseTime))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button {
                    if let volunteer = volunteerManager.volunteers.first(where: { $0.id == response.volunteerId }) {
                        selectedVolunteer = volunteer
                        showingContactInfo = true
                    }
                } label: {
                    Text("查看聯絡")
                        .font(.caption)
                        .fontWeight(.medium)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(6)
                }
            }

            if !response.message.isEmpty {
                Text(response.message)
                    .font(.subheadline)
                    .padding(.leading, 48)
                    .padding(.top, 4)
            }

            if let arrivalTime = response.estimatedArrival {
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.orange)
                        .font(.caption)

                    Text("預計到達：\(formatDate(arrivalTime))")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
                .padding(.leading, 48)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }

    private func formatTimeAgo(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Request Statistics Section
struct RequestStatisticsSection: View {
    let request: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(title: "要求統計", icon: "chart.bar.fill")

            HStack(spacing: 20) {
                StatisticCard(
                    title: "志工數量",
                    value: "\(request.currentVolunteers)/\(request.maxVolunteers)",
                    icon: "person.2.fill",
                    color: .green
                )

                StatisticCard(
                    title: "已進行",
                    value: formatDuration(Date().timeIntervalSince(request.createdAt ?? Date())),
                    icon: "clock.fill",
                    color: .blue
                )
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration / 3600)
        let days = hours / 24
        let remainingHours = hours % 24

        if days > 0 {
            return "\(days)天\(remainingHours)時"
        } else {
            return "\(hours)小時"
        }
    }
}

struct StatisticCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)

            Text(value)
                .font(.headline)
                .fontWeight(.bold)

            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}

// MARK: - Creator Action Buttons Section
struct CreatorActionButtonsSection: View {
    let request: DisasterRequest
    @Binding var showingDeleteAlert: Bool
    let isUpdatingStatus: Bool
    let onMarkAsCompleted: () -> Void
    let onShare: () -> Void
    let onPromote: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            if request.status == .pending || request.status == .active {
                Button {
                    onPromote()
                } label: {
                    HStack {
                        Image(systemName: "megaphone.fill")
                        Text("提升曝光")
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.white)
                    .padding()
                    .background(Color.orange)
                    .cornerRadius(8)
                }
            }

            if request.status != .completed && request.status != .cancelled {
                Button {
                    onMarkAsCompleted()
                } label: {
                    HStack {
                        if isUpdatingStatus {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                        }
                        Text(isUpdatingStatus ? "處理中..." : "標記為已完成")
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.white)
                    .padding()
                    .background(isUpdatingStatus ? Color.gray : Color.green)
                    .cornerRadius(8)
                }
                .disabled(isUpdatingStatus)
            } else if request.status == .completed {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("已完成")
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green.opacity(0.1))
                .cornerRadius(8)
            }

            HStack(spacing: 12) {
                Button {
                    onShare()
                } label: {
                    HStack {
                        Image(systemName: "square.and.arrow.up")
                        Text("分享")
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.blue)
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }

                Button {
                    showingDeleteAlert = true
                } label: {
                    HStack {
                        Image(systemName: "trash.fill")
                        Text("刪除")
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.red)
                    .padding()
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
                }
            }
        }
    }
}

// MARK: - Volunteer Contact View
struct VolunteerContactView: View {
    let volunteer: Volunteer
    let request: DisasterRequest
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Volunteer Header
                VStack(spacing: 12) {
                    Circle()
                        .fill(LinearGradient(
                            gradient: Gradient(colors: [.blue, .purple]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 80, height: 80)
                        .overlay {
                            Text(String(volunteer.name.prefix(1)))
                                .font(.title)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        }

                    Text(volunteer.name)
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("志工聯絡資訊")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                // Contact Information (Only visible to request creator)
                VStack(spacing: 16) {
                    ContactInfoRow(
                        icon: "phone.fill",
                        title: "電話",
                        value: volunteer.phone,
                        action: {
                            if let url = URL(string: "tel://\(volunteer.phone)") {
                                UIApplication.shared.open(url)
                            }
                        }
                    )

                    ContactInfoRow(
                        icon: "envelope.fill",
                        title: "電子信箱",
                        value: volunteer.email,
                        action: {
                            if let url = URL(string: "mailto:\(volunteer.email)") {
                                UIApplication.shared.open(url)
                            }
                        }
                    )

                    ContactInfoRow(
                        icon: "location.fill",
                        title: "地址",
                        value: volunteer.location,
                        action: {
                            
                        }
                    )
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)

                // Skills
                VStack(alignment: .leading, spacing: 8) {
                    Text("專業技能")
                        .font(.headline)
                        .fontWeight(.semibold)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                        ForEach(volunteer.skills, id: \.id) { skill in
                            SkillBadge(skill: skill.category.rawValue)
                        }
                    }
                }

                Spacer()

                // Privacy Notice
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "lock.fill")
                            .foregroundColor(.orange)
                        Text("僅您可以查看此聯絡資訊")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }

                    Text("請妥善使用志工的聯絡資訊，尊重其隱私權")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            }
            .padding()
            .navigationTitle("志工聯絡")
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
}


// MARK: - Edit Request View (Placeholder)
struct EditRequestView: View {
    @Binding var request: DisasterRequest
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Text("編輯救災要求功能開發中...")
                .font(.headline)
                .foregroundColor(.secondary)
                .navigationTitle("編輯要求")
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
}

#Preview {
    NavigationStack {
        MyRequestDetailView(request: DisasterRequest.sampleData[0])
    }
}
