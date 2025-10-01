//
//  UIConstants.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI

// MARK: - UI Constants
struct UIConstants {

    // MARK: - Colors
    struct Colors {
        // 主要品牌色彩
        static let primary = Color.blue
        static let secondary = Color.gray
        static let accent = Color.orange

        // 功能色彩
        static let success = Color.green
        static let warning = Color.orange
        static let error = Color.red
        static let info = Color.blue

        // 分類色彩
        static let medical = Color.red
        static let emergency = Color.orange
        static let education = Color.blue
        static let food = Color.green
        static let shelter = Color.purple
        static let transport = Color.cyan
        static let supply = Color.brown
        static let other = Color.gray
        static let unknown = Color.secondary

        // 背景色彩
        static let backgroundPrimary = Color(.systemBackground)
        static let backgroundSecondary = Color(.systemGray6)
        static let backgroundTertiary = Color(.systemGray5)
    }

    // MARK: - Spacing
    struct Spacing {
        static let extraSmall: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let extraLarge: CGFloat = 32
        static let huge: CGFloat = 48

        // 特定用途的間距
        static let cardPadding: CGFloat = 16
        static let sectionSpacing: CGFloat = 20
        static let itemSpacing: CGFloat = 12
    }

    // MARK: - Corner Radius
    struct CornerRadius {
        static let small: CGFloat = 6
        static let medium: CGFloat = 10
        static let large: CGFloat = 16
        static let extraLarge: CGFloat = 20

        // 特定用途的圓角
        static let card: CGFloat = 12
        static let button: CGFloat = 8
        static let sheet: CGFloat = 16
    }

    // MARK: - Font Sizes
    struct FontSize {
        static let caption: CGFloat = 12
        static let footnote: CGFloat = 13
        static let subheadline: CGFloat = 15
        static let callout: CGFloat = 16
        static let body: CGFloat = 17
        static let headline: CGFloat = 17
        static let title3: CGFloat = 20
        static let title2: CGFloat = 22
        static let title1: CGFloat = 28
        static let largeTitle: CGFloat = 34
    }

    // MARK: - Icon Sizes
    struct IconSize {
        static let small: CGFloat = 16
        static let medium: CGFloat = 20
        static let large: CGFloat = 24
        static let extraLarge: CGFloat = 32
        static let huge: CGFloat = 48

        // 特定用途的圖標尺寸
        static let tabBar: CGFloat = 20
        static let navigationBar: CGFloat = 22
        static let category: CGFloat = 16
        static let annotation: CGFloat = 24
    }

    // MARK: - Animation
    struct Animation {
        static let fast = SwiftUI.Animation.easeInOut(duration: 0.2)
        static let normal = SwiftUI.Animation.easeInOut(duration: 0.3)
        static let slow = SwiftUI.Animation.easeInOut(duration: 0.5)

        // 特定動畫
        static let sheet = SwiftUI.Animation.easeInOut(duration: 0.3)
        static let spring = SwiftUI.Animation.spring(response: 0.6, dampingFraction: 0.8)
    }

    // MARK: - Strings
    struct Strings {
        // Tab 標題
        static let mapTabTitle = "地圖"
        static let volunteerTabTitle = "志工中心"
        static let aboutTabTitle = "關於我們"

        // 通用按鈕文字
        static let save = "儲存"
        static let cancel = "取消"
        static let done = "完成"
        static let edit = "編輯"
        static let delete = "刪除"
        static let confirm = "確認"
        static let retry = "重試"
        static let refresh = "重新整理"

        // 地圖相關
        static let mapTitle = AppConstants.App.displayName
        static let filterTitle = "篩選設定"
        static let noResults = "沒有符合條件的結果"
        static let loading = "載入中..."
        static let updating = "更新地圖中..."

        // 志工相關
        static let volunteerCenter = "志工中心"
        static let addVolunteer = "新增志工"
        static let volunteerList = "志工列表"

        // 關於頁面
        static let aboutUs = "關於我們"
        static let contactUs = "聯絡我們"
        static let appInfo = "應用程式資訊"
        static let developerInfo = "開發者資訊"

        // 電子郵件相關
        static let sendMail = "發送電子郵件"
        static let mailNotAvailable = "電子郵件服務不可用"
        static let copyEmail = "複製電子信箱"
        static let emailCopied = "電子信箱已複製"

        // 錯誤訊息
        static let networkError = "網路連線錯誤"
        static let fileNotFound = "找不到檔案"
        static let parseError = "資料解析錯誤"
        static let unknownError = "未知錯誤"

        // 成功訊息
        static let saveSuccess = "儲存成功"
        static let updateSuccess = "更新成功"
        static let sendSuccess = "發送成功"
    }

    // MARK: - System Images
    struct SystemImages {
        // Tab Bar 圖標
        static let mapTab = "map.fill"
        static let volunteerTab = "person.3.fill"
        static let aboutTab = "info.circle.fill"

        // 導航圖標
        static let back = "chevron.left"
        static let close = "xmark"
        static let menu = "line.3.horizontal"
        static let filter = "line.3.horizontal.decrease.circle"
        static let refresh = "arrow.clockwise"

        // 功能圖標
        static let search = "magnifyingglass"
        static let add = "plus"
        static let edit = "pencil"
        static let delete = "trash"
        static let share = "square.and.arrow.up"
        static let copy = "doc.on.doc"

        // 郵件圖標
        static let mail = "envelope.fill"
        static let mailOpen = "envelope.open.fill"
        static let phone = "phone.fill"

        // 狀態圖標
        static let success = "checkmark.circle.fill"
        static let warning = "exclamationmark.triangle.fill"
        static let error = "xmark.circle.fill"
        static let info = "info.circle.fill"

        // 地圖圖標
        static let location = "location.fill"
        static let mappin = "mappin"
        static let mappinCircle = "mappin.circle.fill"

        // 分類圖標（對應 AnnotationCategory）
        static let medical = "cross.fill"
        static let emergency = "flame.fill"
        static let education = "building.fill"
        static let food = "fork.knife"
        static let shelter = "house.fill"
        static let transport = "bus.fill"
        static let supply = "shippingbox.fill"
        static let other = "mappin"
        static let unknown = "questionmark.circle"
    }

    // MARK: - Layout
    struct Layout {
        // Grid 設定
        static let categoryGridColumns = [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ]

        // 最小尺寸
        static let minimumButtonHeight: CGFloat = 44
        static let minimumTouchTarget: CGFloat = 44

        // 最大寬度
        static let maxContentWidth: CGFloat = 414
        static let maxCardWidth: CGFloat = 600

        // Sheet 高度
        static let sheetMinHeight: CGFloat = 400
        static let sheetMaxHeight: CGFloat = 800
    }
}