//
//  ShareSheet.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import UIKit

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    let excludedActivityTypes: [UIActivity.ActivityType]?

    init(items: [Any], excludedActivityTypes: [UIActivity.ActivityType]? = nil) {
        self.items = items
        self.excludedActivityTypes = excludedActivityTypes
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let activityVC = UIActivityViewController(
            activityItems: items,
            applicationActivities: nil
        )

        activityVC.excludedActivityTypes = excludedActivityTypes

        // iPad 支援
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = UIView()
            popover.sourceRect = CGRect(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }

        return activityVC
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// 預設排除的活動類型
extension ShareSheet {
    static let defaultExcludedActivityTypes: [UIActivity.ActivityType] = [
        .assignToContact,
        .addToReadingList,
        .openInIBooks,
        .saveToCameraRoll
    ]
}