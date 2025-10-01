//
//  MailServicePicker.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import MessageUI

struct MailServicePicker: View {
    let content: MailContent
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var mailManager = EnhancedMailManager.shared
    @State private var showingMessageCompose = false
    @State private var showingAlert = false
    @State private var alertMessage = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                headerSection

                if !mailManager.availableServices.isEmpty {
                    servicesList
                } else {
                    noServicesView
                }
            }
            .padding()
            .navigationTitle("選擇郵件服務")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("取消") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                mailManager.updateAvailableServices()
            }
            .sheet(isPresented: $showingMessageCompose) {
                MessageComposeView(content: content)
            }
            .alert("發送結果", isPresented: $showingAlert) {
                Button("確定") {
                    dismiss()
                }
            } message: {
                Text(alertMessage)
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "envelope.circle.fill")
                .font(.system(size: 50))
                .foregroundColor(.blue)

            Text("選擇發送方式")
                .font(.headline)
                .fontWeight(.semibold)

            Text("請選擇您偏好的郵件服務來發送郵件")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var servicesList: some View {
        VStack(spacing: 12) {
            ForEach(mailManager.availableServices, id: \.self) { service in
                ServiceRow(service: service) {
                    handleServiceSelection(service)
                }
            }
        }
    }

    private var noServicesView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundColor(.orange)

            Text("無可用的郵件服務")
                .font(.headline)

            Text("請確認您的裝置已設定電子郵件帳號")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Button("重新檢查") {
                mailManager.updateAvailableServices()
            }
            .buttonStyle(.bordered)
        }
    }

    private func handleServiceSelection(_ service: MailService) {
        switch service {
        case .appleMessageUI:
            showingMessageCompose = true
        default:
            let success = mailManager.sendMail(content: content, preferredService: service)
            if success {
                alertMessage = "郵件已成功發送"
            } else {
                alertMessage = "發送失敗，請稍後再試"
            }
            showingAlert = true
        }
    }
}

struct ServiceRow: View {
    let service: MailService
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: service.icon)
                    .font(.system(size: 24))
                    .foregroundColor(.blue)
                    .frame(width: 40)

                VStack(alignment: .leading, spacing: 4) {
                    Text(service.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)

                    if let description = serviceDescription(for: service) {
                        Text(description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func serviceDescription(for service: MailService) -> String? {
        switch service {
        case .appleMailUI:
            return "使用 iOS 16+ 內建郵件介面"
        case .appleMessageUI:
            return "使用系統郵件撰寫器"
        case .gmail:
            return "開啟 Gmail App"
        case .outlook:
            return "開啟 Outlook App"
        case .yahooMail:
            return "開啟 Yahoo Mail App"
        case .webMail:
            return "使用瀏覽器開啟郵件"
        }
    }
}

struct MessageComposeView: UIViewControllerRepresentable {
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
        let parent: MessageComposeView

        init(_ parent: MessageComposeView) {
            self.parent = parent
        }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.dismiss()
        }
    }
}

#Preview {
    MailServicePicker(content: MailContent(
        to: "test@example.com",
        subject: "Test Subject",
        body: "Test Body"
    ))
}