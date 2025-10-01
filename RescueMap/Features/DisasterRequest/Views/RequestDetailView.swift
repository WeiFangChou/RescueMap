//
//  RequestDetailView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import MapKit
import Combine

struct RequestDetailView: View {
    let request: DisasterRequest
    @StateObject private var requestManager = DisasterRequestManager.shared
    @StateObject private var volunteerManager = VolunteerManager.shared
    @StateObject private var matchingService = VolunteerMatchingService.shared
    @State private var showingVolunteerContact = false
    @State private var showingVolunteerMatching = false
    @State private var availableVolunteers: [PublicVolunteerInfo] = []
    @State private var isLoadingVolunteers = false
    @State private var cancellables = Set<AnyCancellable>()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header Section
                RequestHeaderSection(request: request)

                // Location Section
                LocationSection(request: request)

                // Required Skills Section
                RequiredSkillsSection(request: request)

                // Volunteer Information Section
                VolunteerInfoSection(
                    request: request,
                    availableVolunteers: availableVolunteers,
                    isLoading: isLoadingVolunteers,
                    showingVolunteerMatching: $showingVolunteerMatching,
                    showingVolunteerContact: $showingVolunteerContact
                )

                // Additional Info Section
                AdditionalInfoSection(request: request)

                // Action Buttons Section
                RequestActionButtonsSection(request: request)
            }
            .padding()
        }
        .navigationTitle("救災要求詳情")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task {
                loadMatchingVolunteers()
            }
        }
        .onDisappear {
            // 清理 Combine 訂閱以防止記憶體洩漏
            cancellables.removeAll()
        }
        .sheet(isPresented: $showingVolunteerMatching) {
            VolunteerMatchingView(disasterRequest: request)
        }
    }

    private func loadMatchingVolunteers() {
        isLoadingVolunteers = true

        // 使用新的志工媒合服務進行快速媒合
        matchingService.findMatchingVolunteers(for: request)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    isLoadingVolunteers = false
                    if case .failure(let error) = completion {
                        #if DEBUG
                        debugPrint("❌ 載入匹配志工失敗: \(error.localizedDescription)")
                        #endif
                    }
                },
                receiveValue: { matches in
                    // 轉換為公開資訊（隱私保護）
                    self.availableVolunteers = matches.map { match in
                        PublicVolunteerInfo(from: match.volunteer)
                    }
                    #if DEBUG
                    debugPrint("✅ 找到 \(matches.count) 個匹配志工")
                    #endif
                }
            )
            .store(in: &cancellables)
    }
}

// MARK: - Request Header Section
struct RequestHeaderSection: View {
    let request: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Priority and Status
            HStack {
                PriorityBadge(priority: request.priority)
                Spacer()
                StatusBadge(status: request.status)
            }

            // Title
            Text(request.title)
                .font(.title2)
                .fontWeight(.bold)

            // Time and Contact Method
            HStack {
                Image(systemName: "clock")
                    .foregroundColor(.secondary)
                Text("發出時間：\(formatDate(request.createdAt ?? Date()))")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Spacer()

                Image(systemName: request.contactMethod.icon)
                    .foregroundColor(.blue)
                Text(request.contactMethod.rawValue)
                    .font(.caption)
                    .foregroundColor(.blue)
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

// MARK: - Location Section
struct LocationSection: View {
    let request: DisasterRequest
    @State private var region: MKCoordinateRegion

    init(request: DisasterRequest) {
        self.request = request
        self._region = State(
            initialValue: MKCoordinateRegion(
                center: request.location.clLocationCoordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RequestSectionHeaderView(title: "地點位置", icon: "location.fill")

            // Address
            Text(request.location.displayAddress)
                .font(.subheadline)
                .padding(.horizontal)

            // Map
            Map {
                Marker(request.title, coordinate: request.location.clLocationCoordinate)
                    .tint(Color(request.priority.color))
            }
            .mapStyle(.standard)
            .frame(height: 200)
            .cornerRadius(8)
            .allowsHitTesting(false)

            // Coordinates
            Text("座標：\(request.location.coordinate.latitude, specifier: "%.4f"), \(request.location.coordinate.longitude, specifier: "%.4f")")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct MapAnnotation: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let title: String

    init(request: DisasterRequest) {
        self.coordinate = request.location.clLocationCoordinate
        self.title = request.title
    }
}

// MARK: - Required Skills Section
struct RequiredSkillsSection: View {
    let request: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RequestSectionHeaderView(title: "所需技能", icon: "wrench.and.screwdriver.fill")

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                ForEach(request.requiredSkills, id: \.self) { skill in
                    SkillBadge(skill: skill)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct SkillBadge: View {
    let skill: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: skillIcon)
                .foregroundColor(.blue)
                .frame(width: 20)

            Text(skillDisplayName)
                .font(.subheadline)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(8)
    }

    private var skillIcon: String {
        switch skill {
        case "medical":
            return "cross.fill"
        case "rescue":
            return "shield.fill"
        case "transportation":
            return "car.fill"
        default:
            return "wrench.and.screwdriver.fill"
        }
    }

    private var skillDisplayName: String {
        switch skill {
        case "medical":
            return "醫療"
        case "rescue":
            return "救援"
        case "transportation":
            return "交通"
        default:
            return skill
        }
    }
}

// MARK: - Volunteer Info Section
struct VolunteerInfoSection: View {
    let request: DisasterRequest
    let availableVolunteers: [PublicVolunteerInfo]
    let isLoading: Bool
    @Binding var showingVolunteerMatching: Bool
    @Binding var showingVolunteerContact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                RequestSectionHeaderView(title: "志工資訊", icon: "person.2.fill")
                Spacer()
                Text("\(request.currentVolunteers)/\(request.maxVolunteers) 人")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.green)
            }

            if isLoading {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("搜尋合適的志工中...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
            } else if availableVolunteers.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "person.crop.circle.badge.questionmark")
                        .font(.title2)
                        .foregroundColor(.orange)

                    Text("目前沒有符合條件的志工")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Button {
                        showingVolunteerMatching = true
                    } label: {
                        HStack {
                            Image(systemName: "brain")
                                .font(.subheadline)
                            Text("智能志工媒合")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(8)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
            } else {
                // Volunteer Preview
                VStack(spacing: 8) {
                    ForEach(availableVolunteers.prefix(3)) { volunteer in
                        VolunteerPreviewRow(volunteer: volunteer)
                    }

                    if availableVolunteers.count > 3 {
                        Button {
                            showingVolunteerMatching = true
                        } label: {
                            HStack {
                                Text("查看全部 \(availableVolunteers.count) 位志工")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                            }
                            .foregroundColor(.blue)
                            .padding()
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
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

struct VolunteerPreviewRow: View {
    let volunteer: PublicVolunteerInfo

    var body: some View {
        HStack {
            Circle()
                .fill(LinearGradient(
                    gradient: Gradient(colors: [.blue, .purple]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: 40, height: 40)
                .overlay {
                    Text(String(volunteer.name.prefix(1)))
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(volunteer.name)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(volunteer.generalLocation)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            HStack(spacing: 4) {
                ForEach(volunteer.skills.prefix(2), id: \.id) { skill in
                    Text(skill.name)
                        .font(.caption2)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.2))
                        .foregroundColor(.green)
                        .cornerRadius(4)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
}

// MARK: - Additional Info Section
struct AdditionalInfoSection: View {
    let request: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RequestSectionHeaderView(title: "其他資訊", icon: "info.circle.fill")

            VStack(spacing: 8) {
                if let duration = request.estimatedDuration {
                    RequestInfoRow(
                        icon: "clock.fill",
                        label: "預計所需時間",
                        value: formatDuration(duration)
                    )
                }

                RequestInfoRow(
                    icon: "person.2.fill",
                    label: "需要志工人數",
                    value: "\(request.maxVolunteers) 人"
                )

                RequestInfoRow(
                    icon: "envelope.fill",
                    label: "聯絡方式",
                    value: request.contactMethod.rawValue
                )
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top) {
                        Image(systemName: "note.text")
                            .foregroundColor(.blue)
                            .frame(width: 20)
                        Text("備註")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                    }
                    

                    Text(request.notes)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.leading, 28)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration / 3600)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)

        if hours > 0 && minutes > 0 {
            return "\(hours) 小時 \(minutes) 分鐘"
        } else if hours > 0 {
            return "\(hours) 小時"
        } else {
            return "\(minutes) 分鐘"
        }
    }
}

// MARK: - Action Buttons Section
private struct RequestActionButtonsSection: View {
    let request: DisasterRequest
    @StateObject private var volunteerManager = VolunteerManager.shared
    @State private var showingVolunteerResponse = false
    @State private var showingShareSheet = false
    @State private var showingReportSheet = false
    @State private var isLoading = false
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var showingResponseForm = false
    @State private var volunteerName = ""
    @State private var volunteerPhone = ""
    @State private var volunteerEmail = ""
    @State private var volunteerMessage = ""
    @State private var selectedSkills: Set<String> = []

    var body: some View {
        VStack(spacing: 12) {
            Button {
                handleVolunteerResponse()
            } label: {
                HStack {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "hand.raised.fill")
                    }
                    Text(isLoading ? "處理中..." : "我要協助")
                }
                .frame(maxWidth: .infinity)
                .foregroundColor(.white)
                .padding()
                .background(isLoading ? Color.gray : Color.green)
                .cornerRadius(8)
            }
            .disabled(isLoading)

            HStack(spacing: 12) {
                Button {
                    shareRequest()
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
                    reportRequest()
                } label: {
                    HStack {
                        Image(systemName: "flag")
                        Text("檢舉")
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.red)
                    .padding()
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
                }
            }
        }
        .alert("通知", isPresented: $showingAlert) {
            Button("確定", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareSheet(items: [createShareContent()])
        }
        .sheet(isPresented: $showingReportSheet) {
            ReportRequestView(request: request)
        }
        .sheet(isPresented: $showingResponseForm) {
            VolunteerResponseFormView(
                request: request,
                volunteerName: $volunteerName,
                volunteerPhone: $volunteerPhone,
                volunteerEmail: $volunteerEmail,
                volunteerMessage: $volunteerMessage,
                selectedSkills: $selectedSkills,
                isLoading: isLoading,
                onSubmit: submitVolunteerResponse,
                onDismiss: { showingResponseForm = false }
            )
        }
    }

    private func handleVolunteerResponse() {
        #if DEBUG
        debugPrint("🙋 志工回應救災要求: \(request.title)")
        #endif

        guard !isLoading else { return }
        showingResponseForm = true
    }

    private func submitVolunteerResponse() {
        guard !volunteerName.isEmpty else {
            alertMessage = "請輸入您的姓名"
            showingAlert = true
            return
        }

        guard !volunteerPhone.isEmpty || !volunteerEmail.isEmpty else {
            alertMessage = "請至少提供電話或電子郵件"
            showingAlert = true
            return
        }

        guard let requestApiId = request.apiId else {
            alertMessage = "救災要求資料錯誤"
            showingAlert = true
            return
        }

        isLoading = true

        let responseRequest = CreateVolunteerResponseRequest(
            requestId: requestApiId,
            volunteerName: volunteerName,
            skills: Array(selectedSkills),
            message: volunteerMessage.isEmpty ? nil : volunteerMessage,
            phone: volunteerPhone.isEmpty ? nil : volunteerPhone,
            email: volunteerEmail.isEmpty ? nil : volunteerEmail,
            preferredContact: !volunteerPhone.isEmpty ? "phone" : "email"
        )

        var cancellables = Set<AnyCancellable>()
        DisasterRequestManager.shared.submitVolunteerResponse(responseRequest)
            .sink(
                receiveCompletion: { completion in
                    self.isLoading = false
                    if case .failure(let error) = completion {
                        self.alertMessage = "提交失敗: \(error.localizedDescription)"
                        self.showingAlert = true
                    }
                },
                receiveValue: { response in
                    self.alertMessage = "回應成功！救災要求發布者會盡快與您聯絡"
                    self.showingAlert = true
                    self.showingResponseForm = false
                    // 清空表單
                    self.volunteerName = ""
                    self.volunteerPhone = ""
                    self.volunteerEmail = ""
                    self.volunteerMessage = ""
                    self.selectedSkills.removeAll()
                }
            )
            .store(in: &cancellables)
    }

    private func shareRequest() {
        #if DEBUG
        debugPrint("📤 分享救災要求: \(request.title)")
        #endif
        showingShareSheet = true
    }

    private func reportRequest() {
        #if DEBUG
        debugPrint("🚩 檢舉救災要求: \(request.title)")
        #endif
        showingReportSheet = true
    }

    private func createShareContent() -> String {
        let shareContent = """
        🆘 救災要求

        標題: \(request.title)
        地點: \(request.location.displayAddress)
        優先級: \(request.priority.rawValue)
        所需技能: \(request.requiredSkills.joined(separator: ", "))

        描述: \(request.description)

        如果您有相關技能且能協助，請透過 RescueMap App 回應此要求。
        """
        return shareContent
    }
}

// MARK: - Helper Views
struct PriorityBadge: View {
    let priority: RequestPriority

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: priority.icon)
            Text(priority.rawValue)
        }
        .font(.caption)
        .fontWeight(.medium)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(priority.color).opacity(0.2))
        .foregroundColor(Color(priority.color))
        .cornerRadius(6)
    }
}

private struct RequestSectionHeaderView: View {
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

private struct RequestInfoRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)

            Text(label)
                .font(.subheadline)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Volunteer List Sheet
struct VolunteerListSheet: View {
    let volunteers: [PublicVolunteerInfo]
    let request: DisasterRequest
    @Binding var showingContact: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(volunteers) { volunteer in
                    VolunteerDetailRow(volunteer: volunteer, request: request)
                }
            }
            .navigationTitle("可協助的志工")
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

struct VolunteerDetailRow: View {
    let volunteer: PublicVolunteerInfo
    let request: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(LinearGradient(
                        gradient: Gradient(colors: [.blue, .purple]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 50, height: 50)
                    .overlay {
                        Text(String(volunteer.name.prefix(1)))
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(volunteer.name)
                        .font(.headline)
                        .fontWeight(.medium)

                    Text(volunteer.generalLocation)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    HStack {
                        Image(systemName: volunteer.isActive ? "checkmark.circle.fill" : "pause.circle.fill")
                            .foregroundColor(volunteer.isActive ? .green : .orange)
                        Text(volunteer.isActive ? "可協助" : "暫停中")
                            .font(.caption)
                            .foregroundColor(volunteer.isActive ? .green : .orange)
                    }
                }

                Spacer()
            }

            // Skills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(volunteer.skills, id: \.id) { skill in
                        let isMatching = request.requiredSkills.contains(skill.category.rawValue)
                        HStack(spacing: 4) {
                            Image(systemName: skill.category.icon)
                                .font(.caption2)
                            Text(skill.name)
                                .font(.caption2)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(isMatching ? Color.green.opacity(0.2) : Color.gray.opacity(0.1))
                        .foregroundColor(isMatching ? .green : .secondary)
                        .cornerRadius(4)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        RequestDetailView(request: DisasterRequest.sampleData[0])
    }
}
