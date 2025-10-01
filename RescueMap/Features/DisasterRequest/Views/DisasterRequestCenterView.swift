//
//  DisasterRequestCenterView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI

struct DisasterRequestCenterView: View {
    @StateObject private var requestManager = DisasterRequestManager.shared
    @State private var selectedTab = 0
    @State private var showingCreateRequest = false
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            VStack {
                // Tab Selector
                Picker("選項", selection: $selectedTab) {
                    Text("所有要求").tag(0)
                    Text("我的要求").tag(1)
                    Text("緊急要求").tag(2)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()

                // Content based on selected tab
                switch selectedTab {
                case 0:
                    AllRequestsView(
                        requests: filteredAllRequests,
                        searchText: $searchText,
                        isLoading: requestManager.isLoading
                    )
                case 1:
                    MyRequestsView(
                        requests: filteredMyRequests,
                        searchText: $searchText,
                        isLoading: requestManager.isLoading
                    )
                case 2:
                    EmergencyRequestsView(
                        requests: emergencyRequests,
                        isLoading: requestManager.isLoading
                    )
                default:
                    AllRequestsView(
                        requests: filteredAllRequests,
                        searchText: $searchText,
                        isLoading: requestManager.isLoading
                    )
                }
            }
            .navigationTitle("救災要求")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingCreateRequest = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.red)
                    }
                }

                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        refreshData()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .sheet(isPresented: $showingCreateRequest) {
                CreateRequestView()
            }
            .onAppear {
                Task {
                    loadInitialData()
                }
            }
            .refreshable {
                await refreshDataAsync()
            }
        }
    }

    // MARK: - Computed Properties

    private var filteredAllRequests: [DisasterRequest] {
        if searchText.isEmpty {
            return requestManager.disasterRequests
        } else {
            return requestManager.disasterRequests.filter { request in
                request.title.localizedCaseInsensitiveContains(searchText) ||
                request.description.localizedCaseInsensitiveContains(searchText) ||
                request.location.displayAddress.localizedCaseInsensitiveContains(searchText) ||
                request.requiredSkills.contains { skill in
                    skill.localizedCaseInsensitiveContains(searchText)
                }
            }
        }
    }

    private var filteredMyRequests: [DisasterRequest] {
        if searchText.isEmpty {
            return requestManager.myRequests
        } else {
            return requestManager.myRequests.filter { request in
                request.title.localizedCaseInsensitiveContains(searchText) ||
                request.description.localizedCaseInsensitiveContains(searchText)
            }
        }
    }

    private var emergencyRequests: [DisasterRequest] {
        return requestManager.getHighPriorityRequests()
    }

    // MARK: - Methods

    private func loadInitialData() {
        guard requestManager.disasterRequests.isEmpty else { return }
        refreshData()
    }

    private func refreshData() {
        requestManager.syncData()
    }

    private func refreshDataAsync() async {
        refreshData()
        // Wait for loading to complete
        while requestManager.isLoading {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 second
        }
    }
}

// MARK: - All Requests View
struct AllRequestsView: View {
    let requests: [DisasterRequest]
    @Binding var searchText: String
    let isLoading: Bool

    var body: some View {
        VStack {
            // Search Bar
            DisasterRequestSearchBarView(searchText: $searchText, placeholder: "搜尋救災要求...")

            if isLoading && requests.isEmpty {
                LoadingView(message: "載入救災要求中...")
            } else if let error = DisasterRequestManager.shared.lastError {
                ErrorStateView(
                    error: error,
                    retryAction: {
                        DisasterRequestManager.shared.syncData()
                    }
                )
            } else if requests.isEmpty {
                EmptyStateView(
                    icon: "exclamationmark.triangle",
                    title: "暫無救災要求",
                    message: "目前沒有任何救災要求"
                )
            } else {
                // Request List
                List {
                    ForEach(requests) { request in
                        NavigationLink(destination: RequestDetailView(request: request)) {
                            RequestRowView(request: request, showCreator: false)
                        }
                    }
                }
                .listStyle(PlainListStyle())
            }
        }
    }
}

// MARK: - My Requests View
struct MyRequestsView: View {
    let requests: [DisasterRequest]
    @Binding var searchText: String
    let isLoading: Bool

    var body: some View {
        VStack {
            // Search Bar
            DisasterRequestSearchBarView(searchText: $searchText, placeholder: "搜尋我的要求...")

            if isLoading && requests.isEmpty {
                LoadingView(message: "載入我的要求中...")
            } else if let error = DisasterRequestManager.shared.lastError {
                ErrorStateView(
                    error: error,
                    retryAction: {
                        DisasterRequestManager.shared.syncData()
                    }
                )
            } else if requests.isEmpty {
                EmptyStateView(
                    icon: "person.crop.circle.badge.plus",
                    title: "您還沒有發出救災要求",
                    message: "點擊右上角的 + 按鈕發出第一個救災要求"
                )
            } else {
                // Request List
                List {
                    ForEach(requests) { request in
                        NavigationLink(destination: MyRequestDetailView(request: request)) {
                            RequestRowView(request: request, showCreator: true)
                        }
                    }
                }
                .listStyle(PlainListStyle())
            }
        }
    }
}

// MARK: - Emergency Requests View
struct EmergencyRequestsView: View {
    let requests: [DisasterRequest]
    let isLoading: Bool

    var body: some View {
        VStack {
            if isLoading && requests.isEmpty {
                LoadingView(message: "載入緊急要求中...")
            } else if let error = DisasterRequestManager.shared.lastError {
                ErrorStateView(
                    error: error,
                    retryAction: {
                        DisasterRequestManager.shared.syncData()
                    }
                )
            } else if requests.isEmpty {
                EmptyStateView(
                    icon: "checkmark.circle",
                    title: "目前沒有緊急要求",
                    message: "太好了！目前沒有緊急救災要求"
                )
            } else {
                // Emergency Banner
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text("緊急救災要求")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                    Text("\(requests.count) 項")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.red.opacity(0.1))
                .cornerRadius(8)
                .padding(.horizontal)

                // Request List
                List {
                    ForEach(requests) { request in
                        NavigationLink(destination: RequestDetailView(request: request)) {
                            RequestRowView(request: request, showCreator: false, isEmergency: true)
                        }
                    }
                }
                .listStyle(PlainListStyle())
            }
        }
    }
}

// MARK: - Request Row View
struct RequestRowView: View {
    let request: DisasterRequest
    let showCreator: Bool
    let isEmergency: Bool

    init(request: DisasterRequest, showCreator: Bool, isEmergency: Bool = false) {
        self.request = request
        self.showCreator = showCreator
        self.isEmergency = isEmergency
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Title and Priority
            HStack {
                Image(systemName: request.priority.icon)
                    .foregroundColor(Color(request.priority.color))
                    .font(.caption)

                Text(request.title)
                    .font(.headline)
                    .fontWeight(.medium)
                    .lineLimit(1)

                Spacer()

                StatusBadge(status: request.status)
            }

            // Description
            Text(request.description)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)

            // Location and Time
            HStack {
                Image(systemName: "location.fill")
                    .foregroundColor(.blue)
                    .font(.caption)

                Text(request.location.displayAddress)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                Spacer()

                Text(formatTimeAgo(request.createdAt ?? Date()))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Skills and Volunteers
            HStack {
                // Required Skills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(request.requiredSkills.prefix(3), id: \.self) { skill in
                            HStack(spacing: 2) {
                                Image(systemName: skillIcon(for: skill))
                                    .font(.caption2)
                                Text(skillDisplayName(for: skill))
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .cornerRadius(4)
                        }

                        if request.requiredSkills.count > 3 {
                            Text("+\(request.requiredSkills.count - 3)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(4)
                        }
                    }
                }

                Spacer()

                // Volunteer Count
                HStack(spacing: 2) {
                    Image(systemName: "person.2.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                    Text("\(request.currentVolunteers)/\(request.maxVolunteers)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
            }

            if isEmergency {
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.red)
                        .font(.caption)
                    Text("需要立即協助")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.red)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func formatTimeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func skillIcon(for skill: String) -> String {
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

    private func skillDisplayName(for skill: String) -> String {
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

// MARK: - Status Badge
struct StatusBadge: View {
    let status: RequestStatus

    var body: some View {
        Text(status.rawValue)
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(status.color).opacity(0.2))
            .foregroundColor(Color(status.color))
            .cornerRadius(4)
    }
}

// MARK: - Search Bar View
private struct DisasterRequestSearchBarView: View {
    @Binding var searchText: String
    let placeholder: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)

            TextField(placeholder, text: $searchText)
                .textFieldStyle(.plain)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(10)
        .padding(.horizontal)
    }
}

// MARK: - Loading View
struct LoadingView: View {
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Empty State View
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundColor(.gray)

            Text(title)
                .font(.headline)
                .fontWeight(.medium)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Error State View
struct ErrorStateView: View {
    let error: NetworkError
    let retryAction: () -> Void
    @State private var isRetrying = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 48))
                .foregroundColor(.red)

            Text("連線發生問題")
                .font(.headline)
                .fontWeight(.medium)

            Text(error.localizedDescription)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Button(action: {
                withAnimation {
                    isRetrying = true
                }

                // 立即清除錯誤狀態
                DisasterRequestManager.shared.lastError = nil

                // 執行重試
                retryAction()

                // 1秒後重置重試狀態（防止按鈕卡住）
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    withAnimation {
                        isRetrying = false
                    }
                }
            }) {
                HStack {
                    if isRetrying {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    }
                    Text(isRetrying ? "重試中..." : "重試")
                }
            }
            .buttonStyle(.borderedProminent)
            .foregroundColor(.white)
            .disabled(isRetrying)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

#Preview {
    DisasterRequestCenterView()
}
