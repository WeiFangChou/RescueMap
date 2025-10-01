//
//  ReportManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import Combine

@MainActor
class ReportManager: ObservableObject {
    static let shared = ReportManager()

    @Published var submittedReports: [RequestReport] = []
    @Published var isLoading = false
    @Published var lastError: NetworkError?

    var cancellables = Set<AnyCancellable>()

    private init() {}

    /// 提交檢舉報告
    func submitReport(_ report: RequestReport) -> AnyPublisher<EmptyResponse, NetworkError> {
        isLoading = true
        lastError = nil

        let parameters: [String: Any] = [
            "requestId": report.requestId.uuidString,
            "reporterId": report.reporterId,
            "reason": report.reason,
            "additionalDetails": report.additionalDetails ?? "",
            "createdAt": ISO8601DateFormatter().string(from: report.createdAt)
        ]

        debugPrint("🚩 提交檢舉報告: \(report.reason)")

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.reportRequest,
            parameters: parameters,
            responseType: EmptyResponse.self
        )
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] _ in
                self?.submittedReports.append(report)
                self?.isLoading = false
                debugPrint("✅ 檢舉報告提交成功")
            },
            receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                    debugPrint("❌ 檢舉報告提交失敗: \(error.localizedDescription)")
                }
            }
        )
        .eraseToAnyPublisher()
    }

    /// 檢查是否已經檢舉過某個要求
    func hasReportedRequest(_ requestId: UUID) -> Bool {
        return submittedReports.contains { $0.requestId == requestId }
    }

    /// 獲取使用者的檢舉歷史
    func fetchReportHistory() -> AnyPublisher<[RequestReport], NetworkError> {
        guard let deviceId = DeviceManager.shared.deviceId else {
            return Fail(error: NetworkError.unauthorized)
                .eraseToAnyPublisher()
        }

        isLoading = true

        return NetworkManager.shared.get(
            endpoint: APIConstants.Endpoints.userReports,
            parameters: ["reporterId": deviceId],
            responseType: ReportListResponse.self
        )
        .map { response in
            return response.data ?? []
        }
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] reports in
                self?.submittedReports = reports
                self?.isLoading = false
            },
            receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                }
            }
        )
        .eraseToAnyPublisher()
    }
}

// MARK: - API Response Models
struct ReportListResponse: Codable {
    let success: Bool
    let data: [RequestReport]?
    let message: String?
}

// MARK: - API Constants Extension
extension APIConstants.Endpoints {
    static let reportRequest = "reports"
    static let userReports = "reports/user"
}