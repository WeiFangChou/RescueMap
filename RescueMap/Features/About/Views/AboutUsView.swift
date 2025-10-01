//
//  AboutUsView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import MessageUI

struct AboutUsView: View {
    @State private var showingFeatureRequest = false
    @State private var showingMailCompose = false
    @State private var mailComposeType: MailType = .general
    @State private var mailContentForCompose: MailContent?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                   
                    // App Header
                    AppHeaderSection()
                    
                    // Disclaimer Section
                    DisclaimerSection()

                    // App Information
                    AppInfoSection()

                    // Settings Section
                    SettingsSection()

                    // Contact Us Section
                    ContactUsSection(
                        showingMailCompose: $showingMailCompose,
                        mailComposeType: $mailComposeType,
                        showingFeatureRequest: $showingFeatureRequest,
                        mailContentForCompose: $mailContentForCompose
                    )

                    // Developer Section
                    DeveloperSection()

                    // Version Section
                    VersionSection()

                    
                    
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .navigationTitle("關於我們")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showingFeatureRequest) {
                FeatureRequestView()
            }
            .sheet(isPresented: $showingMailCompose) {
                if let content = mailContentForCompose {
                    CustomMailComposeView(content: content)
                } else {
                    MailUnavailableView(mailType: mailComposeType)
                }
            }
        }
    }
}

// MARK: - App Header Section
struct AppHeaderSection: View {
    var body: some View {
        VStack(spacing: 16) {
            // App Icon
            RoundedRectangle(cornerRadius: 20)
                .fill(LinearGradient(
                    gradient: Gradient(colors: [.blue, .cyan]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: 100, height: 100)
                .overlay(
                    Image(systemName: "map.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.white)
                )

            VStack(spacing: 8) {
                Text("RescueMap")
                    .font(.title)
                    .fontWeight(.bold)

                Text("災害救援地圖系統")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical)
    }
}

// MARK: - App Info Section
struct AppInfoSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "App 介紹", icon: "info.circle.fill")

            VStack(alignment: .leading, spacing: 12) {
                Text("RescueMap 是一個專為災害救援設計的地圖系統，整合了地理資訊、志工管理和救援資源調度功能。")
                    .font(.body)

                Text("主要功能：")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .padding(.top, 8)

                FeatureRow(icon: "person.3.fill", title: "志工管理(即將推出)", description: "完整的志工註冊、技能分類和調度系統")
                FeatureRow(icon: "arrow.clockwise", title: "即時更新", description: "遠端地圖資料同步，確保資訊最新")
                FeatureRow(icon: "shield.fill", title: "救援專用", description: "針對災害救援場景優化的功能設計")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.blue)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Settings Section
struct SettingsSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "設定", icon: "gear.fill")

            VStack(spacing: 12) {
                NavigationLink(destination: NotificationSettingsView()) {
                    SettingRow(
                        icon: "bell.fill",
                        title: "通知設定",
                        subtitle: "管理推播通知和警報設定",
                        color: .orange
                    )
                }
                .buttonStyle(PlainButtonStyle())

                // 未來可以添加更多設定選項
                SettingRow(
                    icon: "shield.fill",
                    title: "隱私設定",
                    subtitle: "即將推出",
                    color: .gray
                )

                SettingRow(
                    icon: "location.fill",
                    title: "位置設定",
                    subtitle: "即將推出",
                    color: .gray
                )
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct SettingRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(color)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
}

// MARK: - Contact Us Section
struct ContactUsSection: View {
    @Binding var showingMailCompose: Bool
    @Binding var mailComposeType: MailType
    @Binding var showingFeatureRequest: Bool
    @Binding var mailContentForCompose: MailContent?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "聯絡我們", icon: "envelope.fill")

            VStack(spacing: 12) {
                ContactRow(
                    icon: "envelope.fill",
                    title: "一般諮詢",
                    subtitle: AppConstants.Contact.generalEmail,
                    color: .blue
                ) {
                    let content = EnhancedMailManager.shared.createMailContent(for: .general)
                    let result = EnhancedMailManager.shared.sendMailWithFallback(content: content)

                    switch result {
                    case .useMessageUI(let mailContent):
                        mailContentForCompose = mailContent
                        showingMailCompose = true
                    case .sentSuccessfully:
                        break // 已成功發送或開啟外部應用程式
                    case .failed:
                        break // 可以在這裡顯示錯誤訊息
                    }
                }

                ContactRow(
                    icon: "lightbulb.fill",
                    title: "功能許願",
                    subtitle: "新功能建議",
                    color: .orange
                ) {
                    showingFeatureRequest = true
                }

                ContactRow(
                    icon: "person.2.fill",
                    title: "合作邀請",
                    subtitle: "商業合作與技術協作",
                    color: .green
                ) {
                    let content = EnhancedMailManager.shared.createMailContent(for: .partnership)
                    let result = EnhancedMailManager.shared.sendMailWithFallback(content: content)

                    switch result {
                    case .useMessageUI(let mailContent):
                        mailContentForCompose = mailContent
                        showingMailCompose = true
                    case .sentSuccessfully:
                        break // 已成功發送或開啟外部應用程式
                    case .failed:
                        break // 可以在這裡顯示錯誤訊息
                    }
                }

                ContactRow(
                    icon: "exclamationmark.triangle.fill",
                    title: "問題回報",
                    subtitle: "Bug 回報與技術支援",
                    color: .red
                ) {
                    let content = EnhancedMailManager.shared.createMailContent(for: .bugReport)
                    let result = EnhancedMailManager.shared.sendMailWithFallback(content: content)

                    switch result {
                    case .useMessageUI(let mailContent):
                        mailContentForCompose = mailContent
                        showingMailCompose = true
                    case .sentSuccessfully:
                        break // 已成功發送或開啟外部應用程式
                    case .failed:
                        break // 可以在這裡顯示錯誤訊息
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct ContactRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(color)
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(Color(.systemBackground))
            .cornerRadius(8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Developer Section
struct DeveloperSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "開發者", icon: "person.circle.fill")

            VStack(alignment: .leading, spacing: 12) {
                DeveloperRow(
                    name: "WeiFang Chou",
                    role: "主要開發者",
                    email: AppConstants.Developer.email
                )

                Text("感謝所有為災害救援技術發展貢獻力量的開發者和志工！")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
                    .padding(.top, 8)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct DeveloperRow: View {
    let name: String
    let role: String
    let email: String

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Circle()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [.blue, .purple]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 50, height: 50)
                .overlay {
                    if let avatarURL = URL(string: "https://github.com/WeiFangChou.png") {
                        AsyncImage(url: avatarURL) { phase in
                            if let image = phase.image {
                                image
                                    .resizable()
                                    .scaledToFill()
                                    .clipShape(Circle())
                            } else {
                                // 載入中 or 失敗 → fallback
                                Text(String(name.prefix(1)))
                                    .font(.headline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            }
                        }
                    } else {
                        Text(String(name.prefix(1)))
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                }

            VStack(alignment: .leading) {
                Text(name)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(email)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Version Section
struct VersionSection: View {
    private var appVersion: String {
        AppConstants.App.version
    }

    private var buildNumber: String {
        AppConstants.App.buildNumber
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "版本資訊", icon: "gear.circle.fill")

            VStack(spacing: 8) {
                AboutInfoRow(label: "版本", value: "\(appVersion) (\(buildNumber))")
                AboutInfoRow(label: "平台", value: "iOS \(UIDevice.current.systemVersion)")
                AboutInfoRow(label: "裝置", value: UIDevice.current.model)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Disclaimer Section
struct DisclaimerSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeaderView(title: "免責聲明", icon: "exclamationmark.triangle.fill")

            VStack(alignment: .leading, spacing: 12) {
                DisclaimerText(
                    text: "本平台僅作為災害相關資訊、志工人力與物資需求的公開與媒合管道，目的在於協助社會資源快速流通。本平台不涉及任何金錢往來、契約承諾，亦不對志工或任務進行管理。"
                )

                DisclaimerText(
                    text: "志工或參與者於行動過程中，應自行評估風險並全權負責自身之人身安全與行為決策。"
                )

                DisclaimerText(
                    text: "本平台不對志工、參與者或第三方在救援過程中可能發生之爭議、糾紛、財物損失、人身傷害或其他法律責任承擔任何責任。"
                )

                DisclaimerText(
                    text: "平台所提供之資訊僅供參考，實際需求與現場狀況請依當地主管機關、任務負責人或官方公告為準。"
                )

                DisclaimerText(
                    text: "若於參與過程中發現不當行為或緊急事件，請立即通報當地主管機關或警方處理；本平台不具調查或執法權限。"
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.orange)
                            .font(.caption)
                        Text("使用本平台即表示您已閱讀、理解並同意上述免責條款。")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.orange)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct DisclaimerText: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill")
                .foregroundColor(.secondary)
                .font(.caption)
                .padding(.top, 2)

            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct AboutInfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Helper Views
private struct AboutSectionHeaderView: View {
    let title: String
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
            Text(title)
                .font(.headline)
                .fontWeight(.semibold)
        }
    }
}

// MARK: - Custom Mail Compose View
struct CustomMailComposeView: UIViewControllerRepresentable {
    let content: MailContent
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = context.coordinator

        composer.setToRecipients([content.to])
        composer.setSubject(content.subject)
        composer.setMessageBody(content.body, isHTML: content.isHTML)

        return composer
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: CustomMailComposeView

        init(_ parent: CustomMailComposeView) {
            self.parent = parent
        }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.dismiss()
        }
    }
}

#Preview {
    AboutUsView()
}
