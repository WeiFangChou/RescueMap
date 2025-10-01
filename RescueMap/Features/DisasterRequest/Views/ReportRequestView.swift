//
//  ReportRequestView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import Combine

struct ReportRequestView: View {
    let request: DisasterRequest
    @Environment(\.dismiss) private var dismiss
    @StateObject private var reportManager = ReportManager.shared

    @State private var selectedReason: ReportReason = .inappropriate
    @State private var customReason = ""
    @State private var additionalDetails = ""
    @State private var isSubmitting = false
    @State private var showingAlert = false
    @State private var alertMessage = ""

    var body: some View {
        NavigationStack {
            reportForm
                .navigationTitle("檢舉救災要求")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("取消") {
                            dismiss()
                        }
                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("提交") {
                            submitReport()
                        }
                        .disabled(!canSubmit || isSubmitting)
                    }
                }
        }
        .alert("檢舉結果", isPresented: $showingAlert) {
            Button("確定") {
                if alertMessage.contains("成功") {
                    dismiss()
                }
            }
        } message: {
            Text(alertMessage)
        }
    }

    private var reportForm: some View {
        Form {
            requestInfoSection
            reasonSection
            customReasonSection
            additionalDetailsSection
        }
    }

    private var requestInfoSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("要檢舉的救災要求")
                    .font(.subheadline)
                    .fontWeight(.medium)

                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(request.title)
                        .font(.subheadline)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Color(.systemGray6))
                .cornerRadius(8)
            }
        }
    }

    private var reasonSection: some View {
        Section {
            ForEach(ReportReason.allCases, id: \.self) { reason in
                ReportReasonRow(
                    reason: reason,
                    isSelected: selectedReason == reason,
                    onSelect: {
                        selectedReason = reason
                    }
                )
            }
        } header: {
            Text("檢舉原因")
        }
    }

    @ViewBuilder
    private var customReasonSection: some View {
        if selectedReason == .other {
            Section {
                TextField("請詳細描述檢舉原因", text: $customReason, axis: .vertical)
                    .lineLimit(2...4)
            } header: {
                Text("請說明原因")
            }
        }
    }

    private var additionalDetailsSection: some View {
        Section {
            TextField("請提供更多詳細資訊（選填）", text: $additionalDetails, axis: .vertical)
                .lineLimit(3...6)
        } header: {
            Text("補充說明")
        } footer: {
            Text("您的檢舉將被保密處理，我們會在 24 小時內審核並回覆。")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var canSubmit: Bool {
        if selectedReason == .other {
            return !customReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }

    private func submitReport() {
        guard !isSubmitting else { return }

        isSubmitting = true

        let reason = selectedReason == .other ? customReason : selectedReason.rawValue

        let report = RequestReport(
            id: UUID(),
            requestId: request.id,
            reporterId: DeviceManager.shared.deviceId ?? "anonymous",
            reason: reason,
            additionalDetails: additionalDetails.isEmpty ? nil : additionalDetails,
            status: .pending,
            createdAt: Date()
        )

        reportManager.submitReport(report)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { completion in
                    isSubmitting = false
                    if case .failure(let error) = completion {
                        alertMessage = "檢舉提交失敗: \(error.localizedDescription)"
                        showingAlert = true
                    }
                },
                receiveValue: { _ in
                    alertMessage = "檢舉已成功提交，我們會在 24 小時內審核並處理。感謝您維護社群安全。"
                    showingAlert = true
                }
            )
            .store(in: &reportManager.cancellables)
    }
}

struct ReportReasonRow: View {
    let reason: ReportReason
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button {
            onSelect()
        } label: {
            HStack {
                Image(systemName: reason.icon)
                    .foregroundColor(reason.color)
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 2) {
                    Text(reason.title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)

                    Text(reason.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundColor(.blue)
                        .fontWeight(.semibold)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

enum ReportReason: String, CaseIterable {
    case inappropriate = "不當內容"
    case spam = "垃圾訊息"
    case fake = "虛假資訊"
    case dangerous = "危險內容"
    case duplicate = "重複發布"
    case harassment = "騷擾行為"
    case other = "其他原因"

    var title: String {
        return rawValue
    }

    var description: String {
        switch self {
        case .inappropriate:
            return "包含不當、冒犯或不合適的內容"
        case .spam:
            return "重複、無意義或垃圾訊息"
        case .fake:
            return "提供虛假或誤導性資訊"
        case .dangerous:
            return "可能造成危險或傷害的內容"
        case .duplicate:
            return "與其他要求重複或相似"
        case .harassment:
            return "騷擾、威脅或歧視行為"
        case .other:
            return "請在下方說明其他檢舉原因"
        }
    }

    var icon: String {
        switch self {
        case .inappropriate:
            return "exclamationmark.bubble.fill"
        case .spam:
            return "envelope.badge.fill"
        case .fake:
            return "questionmark.diamond.fill"
        case .dangerous:
            return "exclamationmark.triangle.fill"
        case .duplicate:
            return "doc.on.doc.fill"
        case .harassment:
            return "person.fill.xmark"
        case .other:
            return "ellipsis.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .inappropriate:
            return .orange
        case .spam:
            return .yellow
        case .fake:
            return .red
        case .dangerous:
            return .red
        case .duplicate:
            return .blue
        case .harassment:
            return .purple
        case .other:
            return .gray
        }
    }
}

struct RequestReport: Codable {
    let id: UUID
    let requestId: UUID
    let reporterId: String
    let reason: String
    let additionalDetails: String?
    let status: ReportStatus
    let createdAt: Date
}

enum ReportStatus: String, Codable {
    case pending = "pending"
    case reviewed = "reviewed"
    case resolved = "resolved"
    case dismissed = "dismissed"
}

#Preview {
    ReportRequestView(request: DisasterRequest.sampleData[0])
}