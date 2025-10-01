//
//  FeatureRequestView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import MessageUI

struct FeatureRequestView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var featureTitle = ""
    @State private var featureDescription = ""
    @State private var selectedCategory: FeatureCategory = .map
    @State private var userEmail = ""
    @State private var showingSubmitAlert = false
    @State private var showingMailCompose = false
    @State private var showingDiscardAlert = false
    @State private var showingMailPicker = false

    enum FeatureCategory: String, CaseIterable {
        case map = "地圖功能"
        case volunteer = "志工管理"
        case ui = "使用者介面"
        case performance = "效能優化"
        case integration = "系統整合"
        case other = "其他"

        var icon: String {
            switch self {
            case .map: return "map"
            case .volunteer: return "person.3"
            case .ui: return "paintbrush"
            case .performance: return "speedometer"
            case .integration: return "link"
            case .other: return "ellipsis.circle"
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("功能描述") {
                    TextField("功能標題", text: $featureTitle)
                        .textFieldStyle(.plain)

                    TextField("詳細說明", text: $featureDescription, axis: .vertical)
                        .lineLimit(5...10)
                        .textFieldStyle(.plain)
                }

                Section("分類") {
                    Picker("功能分類", selection: $selectedCategory) {
                        ForEach(FeatureCategory.allCases, id: \.self) { category in
                            HStack {
                                Image(systemName: category.icon)
                                Text(category.rawValue)
                            }
                            .tag(category)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                }

                Section("聯絡資訊") {
                    TextField("您的電子信箱 (選填)", text: $userEmail)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .textFieldStyle(.plain)

                    Text("我們會透過郵件回覆您的建議進度")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section {
                    Button {
                        submitFeatureRequest()
                    } label: {
                        HStack {
                            Image(systemName: "paperplane.fill")
                            Text("送出")
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundColor(.white)
                        .padding()
                        .background(isFormValid ? Color.blue : Color.gray)
                        .cornerRadius(8)
                    }
                    .disabled(!isFormValid)
                }
            }
            .navigationTitle("功能許願")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        if !featureTitle.isEmpty || !featureDescription.isEmpty {
                            showingDiscardAlert.toggle()
                            return
                        }
                        dismiss()
                    }
                }
            }
            .alert(
                "放棄編輯",
                isPresented: $showingDiscardAlert
            ) {
                Button("放棄", role: .destructive) {
                    dismiss()
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("您確定要放棄目前的輸入內容嗎？")
            }
            .alert("送出成功", isPresented: $showingSubmitAlert) {
                Button("確定") {
                    dismiss()
                }
            } message: {
                Text("感謝您的建議！我們會仔細評估並考慮在未來版本中實作。")
            }
            .sheet(isPresented: $showingMailPicker) {
                let content = EnhancedMailManager.shared.createMailContent(
                    for: .featureRequest,
                    customContent: (title: featureTitle, description: featureDescription)
                )
                MailServicePicker(content: content)
                    .presentationDetents([.height(600)])
            }
        }
    }

    private var isFormValid: Bool {
        !featureTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !featureDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func submitFeatureRequest() {
        let _ = EnhancedMailManager.shared.createMailContent(
            for: .featureRequest,
            customContent: (title: featureTitle, description: featureDescription)
        )
        showingMailPicker = true
    }
}

// MARK: - Mail Compose Views
struct MailComposeView: UIViewControllerRepresentable {
    let mailType: MailType
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = context.coordinator

        composer.setToRecipients([AppConstants.Contact.featureRequestEmail])

        switch mailType {
        case .general:
            composer.setSubject("RescueMap - 一般諮詢")
            composer.setMessageBody("""
            親愛的開發團隊，

            我想諮詢關於 RescueMap 的相關問題：

            [請在此描述您的問題]

            謝謝！
            """, isHTML: false)

        case .featureRequest:
            composer.setSubject("RescueMap - 功能建議")

        case .partnership:
            composer.setSubject("RescueMap - 合作邀請")
            composer.setMessageBody("""
            親愛的開發團隊，

            我們對與 RescueMap 合作很感興趣：

            合作類型：[請說明合作類型]
            組織/公司：[請填寫您的組織或公司名稱]
            聯絡方式：[請提供聯絡資訊]
            合作內容：[請詳細說明合作內容和目標]

            期待您的回覆！
            """, isHTML: false)

        case .bugReport:
            composer.setSubject("RescueMap - 問題回報")
            composer.setMessageBody("""
            親愛的開發團隊，

            我在使用 RescueMap 時遇到了問題：

            問題描述：[請詳細描述問題]
            重現步驟：[請說明如何重現這個問題]
            預期行為：[請說明預期的正確行為]
            裝置資訊：iOS \(UIDevice.current.systemVersion), \(UIDevice.current.model)
            App 版本：\(AppConstants.App.version)

            謝謝！
            """, isHTML: false)
        case .support:
            composer.setSubject("RescueMap - 問題回報")
            composer.setMessageBody("""
            親愛的開發團隊，

            我在使用 RescueMap 時遇到了問題：

            問題描述：[請詳細描述問題]
            重現步驟：[請說明如何重現這個問題]
            預期行為：[請說明預期的正確行為]
            裝置資訊：iOS \(UIDevice.current.systemVersion), \(UIDevice.current.model)
            App 版本：\(AppConstants.App.version)

            謝謝！
            """, isHTML: false)
        }

        return composer
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: MailComposeView

        init(_ parent: MailComposeView) {
            self.parent = parent
        }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.dismiss()
        }
    }
}

struct FeatureRequestMailView: UIViewControllerRepresentable {
    let featureTitle: String
    let featureDescription: String
    let category: FeatureRequestView.FeatureCategory
    let userEmail: String
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = context.coordinator

        composer.setToRecipients([AppConstants.Contact.featureRequestEmail])
        composer.setSubject("RescueMap - 功能建議：\(featureTitle)")

        let messageBody = """
        功能建議詳情：

        標題：\(featureTitle)

        分類：\(category.rawValue)

        詳細說明：
        \(featureDescription)

        \(userEmail.isEmpty ? "" : "聯絡電子信箱：\(userEmail)")

        ---
        裝置資訊：iOS \(UIDevice.current.systemVersion), \(UIDevice.current.model)
        App 版本：\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "未知")
        提交時間：\(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))
        """

        composer.setMessageBody(messageBody, isHTML: false)

        return composer
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: FeatureRequestMailView

        init(_ parent: FeatureRequestMailView) {
            self.parent = parent
        }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.dismiss()
        }
    }
}

struct MailUnavailableView: View {
    let mailType: MailType
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "envelope.badge.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.orange)

                Text("電子郵件服務不可用")
                    .font(.headline)

                Text("請確認您的裝置已設定電子郵件帳號，或直接發送電子郵件至：")
                    .font(.body)
                    .multilineTextAlignment(.center)

                Text(AppConstants.Contact.featureRequestEmail)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.blue)
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)

                Button("複製電子信箱地址") {
                    UIPasteboard.general.string = AppConstants.Contact.featureRequestEmail
                }
                .buttonStyle(.bordered)
            }
            .padding()
            .navigationTitle("無法發送電子郵件")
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
    FeatureRequestView()
}
