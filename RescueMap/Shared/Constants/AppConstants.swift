//
//  AppConstants.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation
import UIKit

// MARK: - App Constants
struct AppConstants {

    // MARK: - App Information
    struct App {
        static let name = "RescueMap"
        static let displayName = "災害救援地圖"
        static let bundleIdentifier = Bundle.main.bundleIdentifier ?? "com.fangs.rescuemap"
        static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        static let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        static var versionString: String {
            return "\(version) (\(buildNumber))"
        }

        static var fullDisplayName: String {
            return "\(displayName) v\(version)"
        }
    }

    // MARK: - Contact Information
    struct Contact {
        static let generalEmail = "rescue@fangs.dev"
        static let developerEmail = "app@fangs.dev"
        static let supportEmail = "rescue@fangs.dev"
        static let partnershipEmail = "rescue@fangs.dev"
        static let bugReportEmail = "rescue@fangs.dev"
        static let featureRequestEmail = "rescue@fangs.dev"

        // 根據類型獲取對應的郵件地址
        static func email(for type: MailType) -> String {
            switch type {
            case .general, .partnership, .bugReport, .support, .featureRequest:
                return generalEmail
            }
        }
    }

    // MARK: - Mail Templates
    struct MailTemplates {
        static func subject(for type: String) -> String {
            return "\(App.name) - \(type)"
        }

        static var deviceInfo: String {
            return """

            ---
            裝置資訊：iOS \(UIDevice.current.systemVersion), \(UIDevice.current.model)
            App 版本：\(App.version)
            發送時間：\(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))
            """
        }

        static func createMailBody(for type: MailType, customContent: String = "") -> String {
            let baseContent = customContent.isEmpty ? defaultContent(for: type) : customContent
            return baseContent + deviceInfo
        }

        private static func defaultContent(for type: MailType) -> String {
            switch type {
            case .general:
                return """
                親愛的開發團隊，

                我想諮詢關於 \(App.displayName) 的相關問題：

                [請在此描述您的問題]

                謝謝您！
                """
            case .featureRequest:
                return """
                親愛的開發團隊，

                我希望在 \(App.displayName) 中新增以下功能：

                功能名稱：[請填寫功能名稱]
                功能描述：[請詳細描述功能需求]
                使用場景：[請說明什麼情況下會使用此功能]

                期待您的回覆！
                """
            case .partnership:
                return """
                親愛的開發團隊，

                我們對與 \(App.displayName) 合作很感興趣：

                合作類型：[請說明合作類型]
                組織/公司：[請填寫您的組織或公司名稱]
                聯絡方式：[請提供聯絡資訊]
                合作內容：[請詳細說明合作內容和目標]

                期待您的回覆！
                """
            case .bugReport:
                return """
                親愛的開發團隊，

                我在使用 \(App.displayName) 時遇到了問題：

                問題描述：[請詳細描述問題]
                重現步驟：[請說明如何重現這個問題]
                預期行為：[請說明預期的正確行為]

                謝謝您的協助！
                """
            case .support:
                return """
                親愛的開發團隊，

                我需要關於 \(App.displayName) 的技術支援：

                問題類型：[請選擇問題類型]
                詳細描述：[請詳細描述遇到的問題]

                謝謝您的協助！
                """
            }
        }
    }

    // MARK: - Developer Information
    struct Developer {
        static let name = "WeiFang Chou"
        static let email = "app@fangs.dev"
        static let company = "Fangs Development"
        static let website = "https://fangs.dev"
        static let github = "https://github.com/WeiFangChou"

        static var contactInfo: String {
            return """
            開發者：\(name)
            公司：\(company)
            郵件：\(email)
            網站：\(website)
            """
        }
    }

    // MARK: - URLs
    struct URLs {
        static let remoteKMZURL = "https://www.google.com/maps/d/u/0/kml?mid=1qOHK91tv68NacIN1GVTDYKn10ojb-t8&resourcekey"
        static let privacyPolicy = "https://fangs.dev/privacy"
        static let termsOfService = "https://fangs.dev/terms"
        static let supportPage = "https://fangs.dev/support"
    }

    // MARK: - File Names
    struct FileNames {
        static let kmzFileName = "googlemap.kmz"
        static let documentsKMZFileName = "downloaded_map.kmz"
    }
}

// MARK: - Mail Type Enum
enum MailType {
    case general
    case featureRequest
    case partnership
    case bugReport
    case support

    var displayName: String {
        switch self {
        case .general:
            return "一般諮詢"
        case .featureRequest:
            return "功能建議"
        case .partnership:
            return "合作邀請"
        case .bugReport:
            return "問題回報"
        case .support:
            return "技術支援"
        }
    }

    var subject: String {
        return AppConstants.MailTemplates.subject(for: displayName)
    }

    var email: String {
        return AppConstants.Contact.email(for: self)
    }
}
