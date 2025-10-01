//
//  ContactService.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import Combine

// MARK: - Contact Service
class ContactService: ObservableObject {
    static let shared = ContactService()

    @Published var isSubmitting = false
    @Published var lastError: NetworkError?
    @Published var lastSubmission: ContactMessageData?

    private var cancellables = Set<AnyCancellable>()

    private init() {}

    /// 提交聯絡訊息
    func submitContactMessage(_ message: ContactMessage) -> AnyPublisher<ContactMessageData, NetworkError> {
        isSubmitting = true
        lastError = nil

        debugPrint("📧 提交聯絡訊息: \(message.subject)")

        return NetworkManager.shared.post(
            endpoint: APIConstants.Endpoints.contact,
            parameters: message,
            responseType: ContactMessageResponse.self
        )
        .map { response in
            guard let data = response.data else {
                throw NetworkError.invalidData
            }
            return data
        }
        .mapError { error in
            if let networkError = error as? NetworkError {
                return networkError
            }
            return NetworkError.unknown(error)
        }
        .receive(on: DispatchQueue.main)
        .handleEvents(
            receiveOutput: { [weak self] data in
                self?.lastSubmission = data
                self?.isSubmitting = false
                debugPrint("✅ 聯絡訊息提交成功: ID \(data.id)")
            },
            receiveCompletion: { [weak self] completion in
                self?.isSubmitting = false
                if case .failure(let error) = completion {
                    self?.lastError = error
                    debugPrint("❌ 聯絡訊息提交失敗: \(error.localizedDescription)")
                }
            }
        )
        .eraseToAnyPublisher()
    }

    /// 創建意見反饋訊息
    func createFeedbackMessage(
        name: String,
        email: String? = nil,
        phone: String? = nil,
        subject: String,
        message: String
    ) -> ContactMessage {
        return ContactMessage(
            name: name,
            email: email,
            phone: phone,
            subject: subject,
            message: message,
            type: "feedback"
        )
    }

    /// 創建志工相關訊息
    func createVolunteerMessage(
        name: String,
        email: String? = nil,
        phone: String? = nil,
        subject: String,
        message: String
    ) -> ContactMessage {
        return ContactMessage(
            name: name,
            email: email,
            phone: phone,
            subject: subject,
            message: message,
            type: "volunteer"
        )
    }

    /// 創建救災要求相關訊息
    func createRequestMessage(
        name: String,
        email: String? = nil,
        phone: String? = nil,
        subject: String,
        message: String,
        requestId: Int? = nil
    ) -> ContactMessage {
        var messageContent = message
        if let requestId = requestId {
            messageContent = "相關救災要求ID: \(requestId)\n\n\(message)"
        }

        return ContactMessage(
            name: name,
            email: email,
            phone: phone,
            subject: subject,
            message: messageContent,
            type: "request"
        )
    }

    /// 創建一般詢問訊息
    func createGeneralMessage(
        name: String,
        email: String? = nil,
        phone: String? = nil,
        subject: String,
        message: String
    ) -> ContactMessage {
        return ContactMessage(
            name: name,
            email: email,
            phone: phone,
            subject: subject,
            message: message,
            type: "general"
        )
    }
}