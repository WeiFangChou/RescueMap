//
//  MapView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import MapKit



struct MapView: View {
    @State private var annotations: [KMLPlacemarkAnnotation] = []
    @State private var overlays: [StyledMKPolygon] = []
    @State private var polylines: [StyledMKPolyline] = []
    @StateObject private var kmzManager = KMZManager.shared
    @State private var showingUpdateAlert = false

    private let remoteKMZURL = "https://www.google.com/maps/d/u/0/kml?mid=1qOHK91tv68NacIN1GVTDYKn10ojb-t8&resourcekey"

    var body: some View {
        NavigationStack {
            ZStack {
                KMZMapView(annotations: annotations, overlays: overlays, polylines: polylines)
                    .edgesIgnoringSafeArea(.all)

                // 更新指示器
                if kmzManager.isUpdating {
                    VStack {
                        Spacer()
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("更新地圖中...")
                                .font(.caption)
                        }
                        .padding()
                        .background(.thinMaterial)
                        .cornerRadius(10)
                        .padding()
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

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
                debugPrint("🎯 App 啟動，開始載入 KMZ 地圖")
                loadKMZMap()
            }
            .alert("地圖更新", isPresented: $showingUpdateAlert) {
                Button("更新") {
                    downloadLatestKMZ()
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("發現新版本的地圖，是否要下載更新？")
            }
        }
    }
       
    private func loadKMZMap() {
        // 使用 KMZManager 決定要載入的檔案（優先使用下載檔案，回退到 bundle 檔案）
        guard let kmzURL = kmzManager.getLocalKMZURL() else {
            debugPrint("找不到任何 KMZ 檔案")
            return
        }

        if kmzURL.path.contains("Documents") {
            debugPrint("📱 載入下載的 KMZ: \(kmzURL.lastPathComponent)")
        } else {
            debugPrint("📦 載入 Resource 中的 KMZ: \(kmzURL.lastPathComponent)")
        }

        debugPrint("載入 KMZ: \(kmzURL)")
        let loader = KMZLoader(kmzURL: kmzURL)

        // 解析 KML
        if let kmlData = loader.loadKML() {
            let parser = KMLParser(data: kmlData, kmzLoader: loader)
            parser.parse()

            debugPrint("解析完成，找到 \(parser.annotations.count) 個標記，\(parser.overlays.count) 個多邊形，\(parser.polylines.count) 個線條")

            debugPrint("🔍 開始處理 \(parser.annotations.count) 個標記的圖標...")
            for (index, annotation) in parser.annotations.enumerated() {
                debugPrint("📌 標記 \(index + 1): \(annotation.title ?? "無標題")")
                debugPrint("   初始狀態 - iconURL: \(annotation.iconURL?.absoluteString ?? "nil"), iconName: \(annotation.iconName ?? "nil")")

                if let href = annotation.iconName {
                    // 如果 href 是本地相對路徑，要透過 KMZLoader 找到對應 URL
                    if let localURL = loader.localFileURL(for: href) {
                        annotation.iconURL = localURL
                        debugPrint("   ✅ 設定本地圖標 URL: \(href) -> \(localURL)")
                    } else {
                        debugPrint("   ❌ 找不到本地 icon: \(href)")
                    }
                }

                debugPrint("   最終狀態 - iconURL: \(annotation.iconURL?.absoluteString ?? "nil"), iconName: \(annotation.iconName ?? "nil")")
            }
            // 更新 @State
            annotations = parser.annotations
            overlays = parser.overlays
            polylines = parser.polylines
        } else {
            debugPrint("找不到 KML 檔案")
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
                    // 重新載入地圖
                    loadKMZMap()
                case .failure(let error):
                    debugPrint("下載失敗: \(error)")
                }
            }
        }
    }
}

#Preview {
    MapView()
        
}


