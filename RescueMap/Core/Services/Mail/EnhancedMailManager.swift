//
//  EnhancedMailManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation
import SwiftUI
import MessageUI
import Combine
#if canImport(MailUI)
import MailUI
#endif

// MARK: - Mail Service Types
enum MailService: String, CaseIterable, Identifiable {
    case appleMailUI = "MailUI"
    case appleMessageUI = "MessageUI"
    case gmail = "Gmail"
    case outlook = "Outlook"
    case yahooMail = "Yahoo Mail"
    case webMail = "Web Mail"

    var id: String { rawValue }

    var displayName: String {
        return rawValue
    }

    var icon: String {
        switch self {
        case .appleMailUI, .appleMessageUI:
            return "envelope.fill"
        case .gmail:
            return "envelope.badge.fill"
        case .outlook:
            return "envelope.circle.fill"
        case .yahooMail:
            return "envelope.open.fill"
        case .webMail:
            return "safari.fill"
        }
    }

    var urlScheme: String? {
        switch self {
        case .gmail:
            return "googlegmail://"
        case .outlook:
            return "ms-outlook://"
        case .yahooMail:
            return "ymail://"
        default:
            return nil
        }
    }

    var webURL: String? {
        switch self {
        case .gmail:
            return "https://mail.google.com/mail/"
        case .outlook:
            return "https://outlook.live.com/"
        case .yahooMail:
            return "https://mail.yahoo.com/"
        case .webMail:
            return "https://www.icloud.com/mail/"
        default:
            return nil
        }
    }
}

// MARK: - Mail Content
struct MailContent {
    let to: String
    let subject: String
    let body: String
    let isHTML: Bool

    init(to: String, subject: String, body: String, isHTML: Bool = false) {
        self.to = to
        self.subject = subject
        self.body = body
        self.isHTML = isHTML
    }
}

// MARK: - Mail Send Result
enum MailSendResult {
    case useMessageUI(MailContent)
    case sentSuccessfully
    case failed
}

// MARK: - Enhanced Mail Manager
class EnhancedMailManager: ObservableObject {
    static let shared = EnhancedMailManager()

    @Published var availableServices: [MailService] = []

    private init() {
        updateAvailableServices()
    }

    // MARK: - Public Methods

    func updateAvailableServices() {
        var services: [MailService] = []

        // Check MailUI (iOS 16+)
        if #available(iOS 16.0, *) {
            #if canImport(MailUI)
            if MUMailComposeViewController.canSendMail() {
                services.append(.appleMailUI)
            }
            #endif
        }

        // Check MessageUI
        if MFMailComposeViewController.canSendMail() {
            services.append(.appleMessageUI)
        }

        // Check external mail apps
        for service in [MailService.gmail, .outlook, .yahooMail] {
            if isAppInstalled(service) {
                services.append(service)
            }
        }

        // Always add web mail as fallback
        services.append(.webMail)

        DispatchQueue.main.async {
            self.availableServices = services
        }
    }

    func sendMail(content: MailContent, preferredService: MailService? = nil) -> Bool {
        let service = preferredService ?? availableServices.first ?? .webMail

        switch service {
        case .appleMailUI:
            return sendWithMailUI(content: content)
        case .appleMessageUI:
            return sendWithMessageUI(content: content)
        case .gmail, .outlook, .yahooMail:
            return sendWithExternalApp(service: service, content: content)
        case .webMail:
            return sendWithWebMail(content: content)
        }
    }

    func sendMailWithFallback(content: MailContent) -> MailSendResult {
        // 優先嘗試內建電子郵件系統
        if MFMailComposeViewController.canSendMail() {
            return .useMessageUI(content)
        }

        // 嘗試外部電子郵件應用程式，按優先順序
        let externalServices: [MailService] = [.gmail, .yahooMail, .outlook]

        for service in externalServices {
            if isAppInstalled(service) {
                let success = sendWithExternalApp(service: service, content: content)
                if success {
                    return .sentSuccessfully
                }
            }
        }

        // 最後使用網頁電子郵件
        let success = sendWithWebMail(content: content)
        return success ? .sentSuccessfully : .failed
    }

    func createMailContent(for type: MailType, customContent: (title: String, description: String)? = nil) -> MailContent {
        let email = type.email
        let subject = type.subject

        var body: String

        switch type {
        case .featureRequest:
            if let customContent = customContent {
                body = """
                功能建議詳情：

                標題：\(customContent.title)

                詳細說明：
                \(customContent.description)
                """
            } else {
                body = AppConstants.MailTemplates.createMailBody(for: type)
            }
        default:
            body = AppConstants.MailTemplates.createMailBody(for: type, customContent: customContent?.description ?? "")
        }

        return MailContent(
            to: email,
            subject: subject,
            body: body + AppConstants.MailTemplates.deviceInfo
        )
    }

    // MARK: - Private Methods

    private func isAppInstalled(_ service: MailService) -> Bool {
        guard let urlScheme = service.urlScheme,
              let url = URL(string: urlScheme) else {
            return false
        }
        return UIApplication.shared.canOpenURL(url)
    }

    @available(iOS 16.0, *)
    private func sendWithMailUI(content: MailContent) -> Bool {
        #if canImport(MailUI)
        guard MUMailComposeViewController.canSendMail() else {
            return false
        }

        let composer = MUMailComposeViewController()
        composer.setToRecipients([content.to])
        composer.setSubject(content.subject)
        composer.setMessageBody(content.body, isHTML: content.isHTML)

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first,
           let rootViewController = window.rootViewController {
            rootViewController.present(composer, animated: true)
            return true
        }

        return false
        #else
        return false
        #endif
    }

    private func sendWithMessageUI(content: MailContent) -> Bool {
        guard MFMailComposeViewController.canSendMail() else {
            return false
        }

        // This will be handled by the view layer
        // Return true to indicate MessageUI is available
        return true
    }

    private func sendWithExternalApp(service: MailService, content: MailContent) -> Bool {
        guard service.urlScheme != nil else { return false }

        let encodedSubject = content.subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedBody = content.body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        var urlString: String

        switch service {
        case .gmail:
            urlString = "googlegmail://co?to=\(content.to)&subject=\(encodedSubject)&body=\(encodedBody)"
        case .outlook:
            urlString = "ms-outlook://compose?to=\(content.to)&subject=\(encodedSubject)&body=\(encodedBody)"
        case .yahooMail:
            urlString = "ymail://mail/compose?to=\(content.to)&subject=\(encodedSubject)&body=\(encodedBody)"
        default:
            return false
        }

        guard let url = URL(string: urlString) else { return false }

        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
            return true
        }

        return false
    }

    private func sendWithWebMail(content: MailContent) -> Bool {
        let encodedSubject = content.subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedBody = content.body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        let mailtoString = "mailto:\(content.to)?subject=\(encodedSubject)&body=\(encodedBody)"

        guard let url = URL(string: mailtoString) else { return false }

        UIApplication.shared.open(url)
        return true
    }
}

// MARK: - Mail Service Availability
extension EnhancedMailManager {
    var hasNativeMailSupport: Bool {
        return availableServices.contains(.appleMailUI) || availableServices.contains(.appleMessageUI)
    }

    var hasExternalMailApps: Bool {
        return availableServices.contains { service in
            [.gmail, .outlook, .yahooMail].contains(service)
        }
    }

    var preferredService: MailService {
        if availableServices.contains(.appleMailUI) {
            return .appleMailUI
        } else if availableServices.contains(.appleMessageUI) {
            return .appleMessageUI
        } else {
            return availableServices.first ?? .webMail
        }
    }
}
