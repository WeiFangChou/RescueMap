//
//  MapView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import MapKit
import Combine



struct MapView: View {
    @State private var annotations: [KMLPlacemarkAnnotation] = []
    @State private var overlays: [StyledMKPolygon] = []
    @State private var polylines: [StyledMKPolyline] = []
    @StateObject private var kmzManager = KMZManager.shared
    @StateObject private var filterManager = MapFilterManager.shared
    @StateObject private var disasterRequestManager = DisasterRequestManager.shared
    @StateObject private var volunteerManager = VolunteerManager.shared
    @StateObject private var locationManager = LocationManager.shared
    @State private var showingUpdateAlert = false
    @State private var cancellables = Set<AnyCancellable>()

    // 載入狀態管理
    @State private var hasInitialLoad = false
    @State private var isMapLoading = false
    @State private var isDataLoading = false
    @State private var currentMapVersion: String?

    // 計算過濾後的資料
    private var filteredAnnotations: [KMLPlacemarkAnnotation] {
        filterManager.filterAnnotations(annotations)
    }

    private var filteredOverlays: [StyledMKPolygon] {
        filterManager.showPolygons ? overlays : []
    }

    private var filteredPolylines: [StyledMKPolyline] {
        filterManager.showPolylines ? polylines : []
    }

    // 災害要求標記
    private var disasterRequestAnnotations: [DisasterRequestAnnotation] {
        guard filterManager.showDisasterRequests else { return [] }
        let filteredRequests = filterManager.filterDisasterRequests(disasterRequestManager.disasterRequests)
        return filteredRequests.map { DisasterRequestAnnotation(request: $0) }
    }

    // 志工標記
    private var volunteerAnnotations: [VolunteerAnnotation] {
        guard filterManager.showVolunteers else { return [] }
        let filteredVolunteers = filterManager.filterVolunteers(volunteerManager.volunteers)
        return filteredVolunteers.map { VolunteerAnnotation(volunteer: $0) }
    }

    private let remoteKMZURL = AppConstants.URLs.remoteKMZURL

    var body: some View {
        NavigationStack {
            ZStack {
                ZStack {
                    UnifiedMapView(
                        kmlAnnotations: filteredAnnotations,
                        disasterRequestAnnotations: disasterRequestAnnotations,
                        volunteerAnnotations: volunteerAnnotations,
                        overlays: filteredOverlays,
                        polylines: filteredPolylines
                    )
                    .edgesIgnoringSafeArea(.all)

                    // 添加用戶位置按鈕覆蓋層
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Button(action: {
                                centerOnUserLocation()
                            }) {
                                Image(systemName: "location")
                                    .font(.title2)
                                    .foregroundColor(.blue)
                                    .frame(width: 44, height: 44)
                                    .background(Color(.systemBackground))
                                    .clipShape(Circle())
                                    .shadow(radius: 2)
                            }
                            .padding(.trailing, 16)
                            .padding(.bottom, 200) // 避免與底部 UI 重疊
                        }
                    }
                }

                // 過濾摘要
                VStack {
                    Spacer()
                    HStack {
                        if filterManager.hasActiveFilters {
                            FilterSummaryView()
                        }
                        Spacer()
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 100) // 避免與更新按鈕重疊
                }

                // 載入狀態指示器
                VStack {
                    Spacer()

                    // KMZ 更新指示器
                    if kmzManager.isUpdating {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("更新地圖中...")
                                .font(.caption)
                        }
                        .padding()
                        .background(.thinMaterial)
                        .cornerRadius(10)
                        .padding(.bottom, 8)
                    }

                    // 初始載入指示器
                    if isMapLoading && !hasInitialLoad {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("載入地圖數據中...")
                                .font(.caption)
                        }
                        .padding()
                        .background(.thinMaterial)
                        .cornerRadius(10)
                        .padding(.bottom, 8)
                    }

                    // 數據載入指示器
                    if isDataLoading {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("同步災害與志工資訊...")
                                .font(.caption2)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.thinMaterial)
                        .cornerRadius(8)
                        .padding(.bottom, 100)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
#if DEBUG
                
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        filterManager.isFilterPanelExpanded = true
                    } label: {
                        HStack {
                            Image(systemName: filterManager.hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                                .foregroundColor(filterManager.hasActiveFilters ? .blue : .gray)

                            if filterManager.filteredAnnotationsCount < filterManager.totalAnnotationsCount {
                                Text("\(filterManager.filteredAnnotationsCount)")
                                    .font(.caption2)
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
#endif

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                               checkForUpdates()
                           } label: {
                               if #available(iOS 26.0, *) {
                                   Image(systemName: "arrow.clockwise")
                                       .symbolEffect(
                                        .drawOn,
                                        isActive: kmzManager.isUpdating
                                       ) // iOS 17+ 可用
                                       .symbolVariant(.fill)
                                       .foregroundColor(.blue)
                               } else {
                                   // iOS 16 以下用旋轉動畫模擬
                                   Image(systemName: "arrow.clockwise")
                                       .rotationEffect(.degrees(kmzManager.isUpdating ? 360 : 0))
                                       .animation(
                                           kmzManager.isUpdating
                                           ? .linear(duration: 1).repeatForever(autoreverses: false)
                                           : .default,
                                           value: kmzManager.isUpdating
                                       )
                                       .font(.largeTitle)
                                       .foregroundColor(.blue)
                               }
                           }
                    .disabled(kmzManager.isUpdating)
                }
            }
            .onAppear {
                Task {
                    await performInitialLoadIfNeeded()
                }
            }
            .onDisappear {
                // 清理 Combine 訂閱以防止記憶體洩漏
                cancellables.removeAll()
            }
            .alert("地圖更新", isPresented: $showingUpdateAlert) {
                Button("更新") {
                    downloadLatestKMZ()
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("發現新版本的地圖，是否要下載更新？")
            }
            .sheet(isPresented: $filterManager.isFilterPanelExpanded) {
                FilterBottomSheetView()
                    .presentationDetents([.height(400), .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: - 智能載入管理
    @MainActor
    private func performInitialLoadIfNeeded() async {
        // 避免重複載入
        guard !hasInitialLoad && !isMapLoading else {
            #if DEBUG
            debugPrint("🗺️ 已載入或正在載入中，跳過重複載入")
            #endif
            return
        }

        #if DEBUG
        debugPrint("🗺️ 開始初始載入")
        #endif

        // 標記開始載入
        hasInitialLoad = true

        // 載入地圖數據
        loadKMZMap()

        // 載入外部數據
        isDataLoading = true
        loadDisasterRequests()
        loadVolunteers()

        // 請求位置權限
        if locationManager.canRequestLocation {
            locationManager.requestLocationPermission()
        }

        // 監聽數據載入完成
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.isDataLoading = false
        }
    }

    private func loadKMZMap() {
        // 防止重複載入
        guard !isMapLoading else { return }

        isMapLoading = true

        // 使用 KMZManager 決定要載入的檔案（優先使用下載檔案，回退到 bundle 檔案）
        guard let kmzURL = kmzManager.getLocalKMZURL() else {
            #if DEBUG
            debugPrint("找不到任何 KMZ 檔案")
            #endif
            isMapLoading = false
            return
        }

        #if DEBUG
        if kmzURL.path.contains("Documents") {
            debugPrint("📱 載入下載的 KMZ: \(kmzURL.lastPathComponent)")
        } else {
            debugPrint("📦 載入 Resource 中的 KMZ: \(kmzURL.lastPathComponent)")
        }
        debugPrint("載入 KMZ: \(kmzURL)")
        #endif

        // 在背景線程解析 KML 以避免阻塞 UI
        Task.detached(priority: .userInitiated) {
            let loader = KMZLoader(kmzURL: kmzURL)

            // 解析 KML
            guard let kmlData = loader.loadKML() else {
                await MainActor.run {
                    #if DEBUG
                    debugPrint("找不到 KML 檔案")
                    #endif
                }
                return
            }

            let parser = KMLParser(data: kmlData, kmzLoader: loader)
            parser.parse()

            #if DEBUG
            await MainActor.run {
                debugPrint("解析完成，找到 \(parser.annotations.count) 個標記，\(parser.overlays.count) 個多邊形，\(parser.polylines.count) 個線條")
            }
            #endif

            // 處理圖標 URL（在背景線程）
            let processedAnnotations = parser.annotations
            for (index, annotation) in processedAnnotations.enumerated() {
                #if DEBUG
                await MainActor.run {
                    debugPrint("📌 標記 \(index + 1): \(annotation.title ?? "無標題")")
                    debugPrint("   初始狀態 - iconURL: \(annotation.iconURL?.absoluteString ?? "nil"), iconName: \(annotation.iconName ?? "nil")")
                }
                #endif

                if let href = annotation.iconName {
                    // 如果 href 是本地相對路徑，要透過 KMZLoader 找到對應 URL
                    if let localURL = loader.localFileURL(for: href) {
                        annotation.iconURL = localURL
                        #if DEBUG
                        await MainActor.run {
                            debugPrint("   ✅ 設定本地圖標 URL: \(href) -> \(localURL)")
                        }
                        #endif
                    } else {
                        #if DEBUG
                        await MainActor.run {
                            debugPrint("   ❌ 找不到本地 icon: \(href)")
                        }
                        #endif
                    }
                }

                #if DEBUG
                await MainActor.run {
                    debugPrint("   最終狀態 - iconURL: \(annotation.iconURL?.absoluteString ?? "nil"), iconName: \(annotation.iconName ?? "nil")")
                }
                #endif
            }

            // 回到主線程更新 UI
            await MainActor.run {
                self.annotations = processedAnnotations
                self.overlays = parser.overlays
                self.polylines = parser.polylines
                self.isMapLoading = false

                #if DEBUG
                debugPrint("🗺️ KMZ 載入完成")
                #endif
            }
        }
    }

    private func checkForUpdates() {
        Task {
            let hasUpdate = await kmzManager.checkForUpdates(remoteURL: remoteKMZURL)
            if hasUpdate {
                await MainActor.run {
                    showingUpdateAlert = true
                }
            } else {
                debugPrint("沒有可用的更新")
            }
        }
    }

    private func downloadLatestKMZ() {
        Task {
            let result = await kmzManager.downloadKMZ(from: remoteKMZURL)
            await MainActor.run {
                switch result {
                case .success(let url):
                    debugPrint("下載成功: \(url)")
                    // 清理舊檔案
                    kmzManager.cleanOldFiles()
                    // 重置載入狀態並重新載入地圖
                    hasInitialLoad = false
                    loadKMZMap()
                case .failure(let error):
                    debugPrint("下載失敗: \(error)")
                }
            }
        }
    }

    // MARK: - 災害要求載入
    private func loadDisasterRequests() {
        debugPrint("🆘 開始載入災害要求數據")
        disasterRequestManager.fetchAllRequests()
            .sink(
                receiveCompletion: { completion in
                    if case .failure(let error) = completion {
                        debugPrint("❌ 載入災害要求失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { requests in
                    debugPrint("✅ 成功載入 \(requests.count) 個災害要求")
                }
            )
            .store(in: &cancellables)
    }

    // MARK: - 志工載入
    private func loadVolunteers() {
        debugPrint("👥 開始載入志工數據")
        volunteerManager.fetchVolunteers()
            .sink(
                receiveCompletion: { completion in
                    if case .failure(let error) = completion {
                        debugPrint("❌ 載入志工失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { volunteers in
                    debugPrint("✅ 成功載入 \(volunteers.count) 個志工")
                }
            )
            .store(in: &cancellables)
    }

    // MARK: - 用戶位置功能
    private func centerOnUserLocation() {
        // 檢查位置權限
        if locationManager.canRequestLocation {
            locationManager.requestLocationPermission()
        } else if locationManager.hasLocationPermission {
            // 如果有權限，開始位置更新
            locationManager.startLocationUpdates()

            // 等待位置獲得後執行移動
            if let currentLocation = locationManager.currentLocation {
                // TODO: 需要將位置傳遞給 UnifiedMapView 以實現地圖居中
                #if DEBUG
                debugPrint("📍 用戶位置: \(currentLocation.coordinate)")
                #endif
            }
        } else {
            #if DEBUG
            debugPrint("📍 位置權限被拒絕")
            #endif
        }
    }
}

#Preview {
    MapView()
        
}


