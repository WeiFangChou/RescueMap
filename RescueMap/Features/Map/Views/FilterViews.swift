//
//  FilterViews.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI

// MARK: - Color Extension
extension Color {
    init(_ colorName: String) {
        switch colorName.lowercased() {
        case "red":
            self = .red
        case "orange":
            self = .orange
        case "blue":
            self = .blue
        case "green":
            self = .green
        case "purple":
            self = .purple
        case "cyan":
            self = .cyan
        case "brown":
            self = .brown
        case "gray":
            self = .gray
        case "secondary":
            self = .secondary
        default:
            self = .primary
        }
    }
}

// MARK: - Filter Bottom Sheet View
struct FilterBottomSheetView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 標題欄
                FilterHeaderView()

                ScrollView {
                    VStack(spacing: 20) {
                        // 搜尋欄
                        SearchBarView()

                        // 地圖元素顯示選項
                        MapElementsToggleView()

                        // 災害要求篩選
                        DisasterRequestFilterView()

                        // 分類選擇器（KML 標記）
                        CategoryFilterView()

                        // 過濾統計
                        FilterStatsView()
                    }
                    .padding()
                }
            }
            .background(Color(.systemBackground))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarLeading) {
                    Button("重置") {
                        filterManager.resetAllFilters()
                        filterManager.resetDisasterRequestFilters()
                    }
                    .foregroundColor(.red)
                }
            }
            .navigationTitle("篩選設定")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Filter Header View
struct FilterHeaderView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        VStack(spacing: 8) {
            // 拖拽指示器
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(.systemGray4))
                .frame(width: 36, height: 4)
                .padding(.top, 8)

            // 統計資訊
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("顯示結果")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("\(filterManager.filteredAnnotationsCount) / \(filterManager.totalAnnotationsCount)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                }

                Spacer()

                if filterManager.hasActiveFilters {
                    Text("已套用篩選")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(8)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 8)

            Divider()
        }
    }
}

// MARK: - Filter Panel View (保留原版本以備不時之需)
struct FilterPanelView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        VStack(spacing: 16) {
            // 搜尋欄
            SearchBarView()

            // 分類選擇器
            CategoryFilterView()

            // 地圖元素顯示選項
            MapElementsToggleView()

            // 控制按鈕
            FilterControlButtonsView()
        }
        .padding()
        .background(.thinMaterial)
        .cornerRadius(16)
        .shadow(radius: 8)
        .padding(.horizontal)
        .padding(.top, 8)
    }
}

// MARK: - Search Bar View
struct SearchBarView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)

            TextField("搜尋地點、分類或描述...", text: $filterManager.searchText)
                .textFieldStyle(.plain)

            if !filterManager.searchText.isEmpty {
                Button {
                    filterManager.clearSearchText()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }
}

// MARK: - Category Filter View
struct CategoryFilterView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("分類篩選")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                Button("全選") {
                    filterManager.selectAllCategories()
                }
                .font(.caption)
                .foregroundColor(.blue)

                Button("清除") {
                    filterManager.deselectAllCategories()
                }
                .font(.caption)
                .foregroundColor(.red)
                .padding(.leading, 8)
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(AnnotationCategory.allCases, id: \.id) { category in
                    CategoryFilterButton(category: category)
                }
            }
        }
    }
}

// MARK: - Category Filter Button
struct CategoryFilterButton: View {
    let category: AnnotationCategory
    @ObservedObject private var filterManager = MapFilterManager.shared

    private var isSelected: Bool {
        filterManager.selectedCategories.contains(category)
    }

    var body: some View {
        Button {
            filterManager.toggleCategory(category)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: category.icon)
                    .font(.system(size: 16))
                    .foregroundColor(isSelected ? .white : Color(category.color))

                Text(category.rawValue)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color(category.color) : Color(.systemGray6))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(category.color), lineWidth: isSelected ? 0 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Map Elements Toggle View
struct MapElementsToggleView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("地圖元素")
                .font(.headline)
                .fontWeight(.semibold)

            VStack(spacing: 8) {
                MapElementToggle(
                    title: "救災要求",
                    icon: "exclamationmark.triangle.fill",
                    isOn: $filterManager.showDisasterRequests
                )

                MapElementToggle(
                    title: "志工位置",
                    icon: "person.2.fill",
                    isOn: $filterManager.showVolunteers
                )

                MapElementToggle(
                    title: "KML 標記點",
                    icon: "mappin.circle.fill",
                    isOn: $filterManager.showAnnotations
                )

                MapElementToggle(
                    title: "區域範圍",
                    icon: "square.fill",
                    isOn: $filterManager.showPolygons
                )

                MapElementToggle(
                    title: "路線軌跡",
                    icon: "line.diagonal",
                    isOn: $filterManager.showPolylines
                )
            }
        }
    }
}

// MARK: - Map Element Toggle
struct MapElementToggle: View {
    let title: String
    let icon: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(isOn ? .blue : .gray)
                .frame(width: 20)

            Text(title)
                .font(.subheadline)

            Spacer()

            Toggle("", isOn: $isOn)
                .labelsHidden()
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Filter Stats View
struct FilterStatsView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    private var hiddenElements: [String] {
        var elements: [String] = []
        if !filterManager.showAnnotations { elements.append("標記") }
        if !filterManager.showPolygons { elements.append("區域") }
        if !filterManager.showPolylines { elements.append("路線") }
        return elements
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("篩選摘要")
                .font(.headline)
                .fontWeight(.semibold)

            if filterManager.hasActiveFilters {
                VStack(alignment: .leading, spacing: 8) {
                    if !filterManager.searchText.isEmpty {
                        FilterStatRow(
                            icon: "magnifyingglass",
                            title: "搜尋",
                            value: "\"\(filterManager.searchText)\""
                        )
                    }

                    if filterManager.selectedCategories.count != AnnotationCategory.allCases.count {
                        FilterStatRow(
                            icon: "tag",
                            title: "分類",
                            value: "\(filterManager.selectedCategories.count)/\(AnnotationCategory.allCases.count) 個"
                        )
                    }

                    if !hiddenElements.isEmpty {
                        FilterStatRow(
                            icon: "eye.slash",
                            title: "隱藏",
                            value: hiddenElements.joined(separator: "、")
                        )
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(10)
            } else {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("顯示所有內容")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(10)
            }
        }
    }
}

// MARK: - Filter Stat Row
struct FilterStatRow: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)

            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
    }
}

// MARK: - Filter Control Buttons View (保留原版本)
struct FilterControlButtonsView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        HStack(spacing: 12) {
            Button("重置篩選") {
                filterManager.resetAllFilters()
            }
            .font(.subheadline)
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            .cornerRadius(8)

            Button("收起面板") {
                withAnimation(.easeInOut(duration: 0.3)) {
                    filterManager.toggleFilterPanel()
                }
            }
            .font(.subheadline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color.blue)
            .cornerRadius(8)
        }
    }
}

// MARK: - Filter Summary View
struct FilterSummaryView: View {
    @ObservedObject private var filterManager = MapFilterManager.shared

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(.blue)
                        .font(.caption)

                    Text("顯示 \(filterManager.filteredAnnotationsCount) / \(filterManager.totalAnnotationsCount) 個標記")
                        .font(.caption)
                        .fontWeight(.medium)
                }

                if filterManager.hasActiveFilters {
                    Text(filterManager.filterSummary)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thinMaterial)
        .cornerRadius(12)
        .shadow(radius: 4)
    }
}

// MARK: - Previews
#Preview("Filter Bottom Sheet") {
    FilterBottomSheetView()
}

#Preview("Filter Panel") {
    FilterPanelView()
        .previewLayout(.sizeThatFits)
}

#Preview("Search Bar") {
    SearchBarView()
        .previewLayout(.sizeThatFits)
        .padding()
}

#Preview("Category Filter") {
    CategoryFilterView()
        .previewLayout(.sizeThatFits)
        .padding()
}

#Preview("Filter Summary") {
    FilterSummaryView()
        .previewLayout(.sizeThatFits)
        .padding()
}

#Preview("Filter Stats") {
    FilterStatsView()
        .previewLayout(.sizeThatFits)
        .padding()
}
