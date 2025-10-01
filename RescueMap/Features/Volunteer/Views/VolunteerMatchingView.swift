//
//  VolunteerMatchingView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import Combine

// MARK: - 志工媒合結果視圖
struct VolunteerMatchingView: View {
    let disasterRequest: DisasterRequest
    @StateObject private var matchingService = VolunteerMatchingService.shared
    @State private var matches: [VolunteerMatch] = []
    @State private var isLoading = false
    @State private var selectedMatch: VolunteerMatch?
    @State private var showingMatchDetail = false
    @State private var cancellables = Set<AnyCancellable>()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 災害要求資訊
                DisasterRequestSummaryCard(request: disasterRequest)
                    .padding()

                // 媒合結果列表
                if isLoading {
                    ProgressView("正在尋找合適的志工...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if matches.isEmpty {
                    EmptyMatchesView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(matches, id: \.volunteer.id) { match in
                                VolunteerMatchCard(
                                    match: match,
                                    disasterRequest: disasterRequest
                                ) {
                                    selectedMatch = match
                                    showingMatchDetail = true
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("志工媒合")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("重新搜尋") {
                        performMatching()
                    }
                    .disabled(isLoading)
                }
            }
            .onAppear {
                performMatching()
            }
            .sheet(isPresented: $showingMatchDetail) {
                if let match = selectedMatch {
                    VolunteerMatchDetailView(
                        match: match,
                        disasterRequest: disasterRequest
                    )
                }
            }
        }
    }

    private func performMatching() {
        isLoading = true
        let parameters = disasterRequest.priority == .emergency ?
            MatchingParameters.emergency : MatchingParameters.default

        matchingService.findMatchingVolunteers(for: disasterRequest, parameters: parameters)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    isLoading = false
                    if case .failure(let error) = completion {
                        debugPrint("❌ 媒合失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { matchedVolunteers in
                    matches = matchedVolunteers
                }
            )
            .store(in: &cancellables)
    }
}

// MARK: - 災害要求摘要卡片
struct DisasterRequestSummaryCard: View {
    let request: DisasterRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: request.priority.icon)
                    .foregroundColor(Color(request.priority.color))
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(request.title)
                        .font(.headline)
                        .fontWeight(.semibold)

                    Text(request.priority.rawValue)
                        .font(.subheadline)
                        .foregroundColor(Color(request.priority.color))
                }

                Spacer()

                Text(request.status.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(request.status.color).opacity(0.2))
                    .foregroundColor(Color(request.status.color))
                    .cornerRadius(6)
            }

            Text(request.location.displayAddress)
                .font(.subheadline)
                .foregroundColor(.secondary)

            if !request.requiredSkills.isEmpty {
                HStack {
                    Text("需要技能:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    ForEach(request.requiredSkills, id: \.self) { skill in
                        Text(skill.rawValue)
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
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - 志工媒合卡片
struct VolunteerMatchCard: View {
    let match: VolunteerMatch
    let disasterRequest: DisasterRequest
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                // 志工基本資訊
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(match.volunteer.name)
                            .font(.headline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)

                        HStack {
                            ForEach(0..<Int(match.volunteer.rating), id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .foregroundColor(.yellow)
                                    .font(.caption)
                            }
                            Text("(\(String(format: "%.1f", match.volunteer.rating)))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        MatchConfidenceBadge(confidence: match.confidenceLevel)

                        Text(match.scorePercentage)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(Color(match.confidenceLevel.color))
                    }
                }

                // 距離和時間資訊
                HStack {
                    HStack(spacing: 4) {
                        Image(systemName: "location")
                            .foregroundColor(.blue)
                            .font(.caption)
                        Text(match.formattedDistance)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .foregroundColor(.orange)
                            .font(.caption)
                        Text("約 \(match.formattedArrivalTime)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                // 技能匹配
                if !match.skillMatches.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("匹配技能")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(match.skillMatches, id: \.self) { skill in
                                    SkillMatchBadge(skill: skill)
                                }
                            }
                            .padding(.horizontal, 1)
                        }
                    }
                }

                // 動作按鈕
                HStack(spacing: 12) {
                    Button("聯絡志工") {
                        contactVolunteer(match.volunteer)
                    }
                    .font(.subheadline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .cornerRadius(8)

                    Button("查看詳情") {
                        onTap()
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func contactVolunteer(_ volunteer: Volunteer) {
        // 只有災害要求的創建者才能看到完整聯絡資訊
        guard let deviceId = DeviceManager.shared.deviceId,
              deviceId == disasterRequest.creatorDeviceId else {
            debugPrint("⚠️ 無權限查看志工聯絡資訊")
            return
        }

        debugPrint("📞 聯絡志工: \(volunteer.name)")
        // TODO: 實現聯絡功能（電話、訊息等）
    }
}

// MARK: - 匹配信心等級徽章
struct MatchConfidenceBadge: View {
    let confidence: MatchConfidence

    var body: some View {
        Text(confidence.description)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(confidence.color).opacity(0.2))
            .foregroundColor(Color(confidence.color))
            .cornerRadius(4)
    }
}

// MARK: - 技能匹配徽章
struct SkillMatchBadge: View {
    let skill: VolunteerSkill.SkillCategory

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: skill.icon)
                .font(.caption2)
            Text(skill.rawValue)
                .font(.caption2)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Color.green.opacity(0.1))
        .foregroundColor(.green)
        .cornerRadius(6)
    }
}

// MARK: - 空媒合結果視圖
struct EmptyMatchesView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.3.sequence")
                .font(.system(size: 60))
                .foregroundColor(.gray)

            Text("找不到合適的志工")
                .font(.headline)
                .fontWeight(.medium)

            Text("請嘗試調整搜尋條件或稍後再試")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Button("擴大搜尋範圍") {
                // TODO: 實現擴大搜尋範圍功能
            }
            .font(.subheadline)
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.blue)
            .cornerRadius(8)
        }
        .padding()
    }
}

#Preview {
    VolunteerMatchingView(disasterRequest: DisasterRequest.sampleData[0])
}