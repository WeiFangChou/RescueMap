//
//  KMLMapView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//


import SwiftUI
import MapKit

class AsyncAnnotationView: MKAnnotationView {
    private var currentTask: URLSessionDataTask?

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setupView()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setupView()
    }

    private func setupView() {
        frame = CGRect(x: 0, y: 0, width: 32, height: 32)
        centerOffset = CGPoint(x: 0, y: -frame.size.height / 2)
        canShowCallout = true
    }

    func loadImage(from url: URL) {
        currentTask?.cancel()

        // 設置默認圖標
        let defaultImage = UIImage(systemName: "mappin.circle.fill")?.withTintColor(.blue, renderingMode: .alwaysOriginal)
        image = defaultImage
        debugPrint("🔄 AsyncAnnotationView 開始載入遠端圖標: \(url)")

        currentTask = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    debugPrint("   ❌ 網路錯誤: \(error.localizedDescription)")
                    let errorImage = UIImage(systemName: "exclamationmark.triangle.fill")?.withTintColor(.red, renderingMode: .alwaysOriginal)
                    self?.image = errorImage
                    return
                }

                guard let self = self,
                      let data = data,
                      let downloadedImage = UIImage(data: data) else {
                    debugPrint("   ❌ 圖標載入失敗: 無法解析圖片數據")
                    let errorImage = UIImage(systemName: "exclamationmark.triangle.fill")?.withTintColor(.red, renderingMode: .alwaysOriginal)
                    self?.image = errorImage
                    return
                }

                // 調整圖標大小
                let targetSize = CGSize(width: 32, height: 32)
                let resizedImage = self.resizeImage(image: downloadedImage, targetSize: targetSize)
                self.image = resizedImage
                debugPrint("   ✅ 成功載入並設定遠端圖標: \(url)")
            }
        }
        currentTask?.resume()
    }

    private func resizeImage(image: UIImage, targetSize: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        currentTask?.cancel()
        currentTask = nil
        image = nil
    }
}
// MARK: - SwiftUI MapView Wrapper
struct KMZMapView: UIViewRepresentable {
    var annotations: [KMLPlacemarkAnnotation]
    var overlays: [StyledMKPolygon]
    var polylines: [StyledMKPolyline]
    
    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.addAnnotations(annotations)
        map.addOverlays(overlays)
        map.addOverlays(polylines)

        // 設定地圖顯示區域（延遲執行以確保地圖已準備好）
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if let mapRect = self.calculateMapRect() {
                let padding = UIEdgeInsets(top: 80, left: 80, bottom: 80, right: 80)
                map.setVisibleMapRect(mapRect, edgePadding: padding, animated: true)
                debugPrint("🗺️ 自動縮放地圖以包含所有內容")
            } else {
                debugPrint("🗺️ 沒有內容可顯示，設定預設台灣視圖")
                // 設定預設台灣地區視圖
                let taiwanCenter = CLLocationCoordinate2D(latitude: 23.8, longitude: 121.0)
                let region = MKCoordinateRegion(center: taiwanCenter, latitudinalMeters: 400000, longitudinalMeters: 400000)
                map.setRegion(region, animated: true)
            }
        }

        return map
    }

    private func calculateMapRect() -> MKMapRect? {
        var mapRect = MKMapRect.null

        // 加入 annotations 的座標
        for annotation in annotations {
            let point = MKMapPoint(annotation.coordinate)
            let annotationRect = MKMapRect(x: point.x, y: point.y, width: 0, height: 0)
            mapRect = mapRect.union(annotationRect)
        }

        // 加入 polylines 的座標
        for polyline in polylines {
            let polylineRect = polyline.boundingMapRect
            mapRect = mapRect.union(polylineRect)
        }

        // 加入 polygons 的座標
        for polygon in overlays {
            let polygonRect = polygon.boundingMapRect
            mapRect = mapRect.union(polygonRect)
        }

        // 如果沒有任何內容，返回 nil
        if mapRect.isNull {
            return nil
        }

        // 確保最小顯示範圍，避免縮放太近
        let minSize: Double = 1000 // 最小地圖範圍（公尺）
        if mapRect.size.width < minSize {
            let centerX = mapRect.midX
            mapRect = MKMapRect(x: centerX - minSize/2, y: mapRect.minY, width: minSize, height: mapRect.size.height)
        }
        if mapRect.size.height < minSize {
            let centerY = mapRect.midY
            mapRect = MKMapRect(x: mapRect.minX, y: centerY - minSize/2, width: mapRect.size.width, height: minSize)
        }

        debugPrint("📍 計算地圖範圍: 包含 \(annotations.count) 個標記, \(polylines.count) 個線條, \(overlays.count) 個多邊形")
        debugPrint("📏 地圖範圍大小: \(Int(mapRect.size.width))m x \(Int(mapRect.size.height))m")
        return mapRect
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // 清除舊的 annotations 和 overlays
        uiView.removeAnnotations(uiView.annotations)
        uiView.removeOverlays(uiView.overlays)

        // 添加新的 annotations 和 overlays
        uiView.addAnnotations(annotations)
        uiView.addOverlays(overlays)
        uiView.addOverlays(polylines)

        debugPrint("MapView 更新: \(annotations.count) 個標記, \(overlays.count) 個多邊形, \(polylines.count) 個線條")

        // 自動縮放到包含所有內容（較短延遲，因為地圖已經準備好）
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            if let mapRect = self.calculateMapRect() {
                let padding = UIEdgeInsets(top: 80, left: 80, bottom: 80, right: 80)
                uiView.setVisibleMapRect(mapRect, edgePadding: padding, animated: true)
                debugPrint("🔄 更新後自動縮放地圖")
            }
        }
    }
    
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    class Coordinator: NSObject, MKMapViewDelegate {
        var parent: KMZMapView
        init(_ parent: KMZMapView) { self.parent = parent }
        
        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let kmlAnnotation = annotation as? KMLPlacemarkAnnotation else { return nil }

            debugPrint("正在為標記創建視圖: \(kmlAnnotation.title ?? "無標題")")

            let identifier = "KMLAnnotation"
            var annotationView = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? AsyncAnnotationView

            if annotationView == nil {
                annotationView = AsyncAnnotationView(annotation: kmlAnnotation, reuseIdentifier: identifier)
                annotationView?.canShowCallout = true
                annotationView?.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
                debugPrint("創建新的 annotation view")
            } else {
                annotationView?.annotation = kmlAnnotation
                debugPrint("重用現有的 annotation view")
            }

            guard let view = annotationView else {
                debugPrint("創建 annotation view 失敗")
                return nil
            }

            // 處理圖標載入
            debugPrint("🖼️ 開始處理標記圖標載入：")
            debugPrint("   iconURL: \(kmlAnnotation.iconURL?.absoluteString ?? "nil")")
            debugPrint("   iconName: \(kmlAnnotation.iconName ?? "nil")")

            if let url = kmlAnnotation.iconURL {
                debugPrint("📥 發現 iconURL，開始載入: \(url)")
                if url.isFileURL {
                    // 本地檔案
                    debugPrint("   這是本地檔案，嘗試直接載入...")
                    if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                        let targetSize = CGSize(width: 32, height: 32)
                        view.image = resizeImage(image: image, targetSize: targetSize)
                        debugPrint("   ✅ 成功載入本地圖標: \(url.lastPathComponent)")
                    } else {
                        debugPrint("   ❌ 本地圖標載入失敗: \(url)")
                        view.image = UIImage(systemName: "exclamationmark.triangle.fill")?.withTintColor(.orange, renderingMode: .alwaysOriginal)
                    }
                } else {
                    // 遠端 URL
                    debugPrint("   這是遠端 URL，使用 AsyncAnnotationView 載入...")
                    view.loadImage(from: url)
                }
            } else if let iconName = kmlAnnotation.iconName {
                // App bundle 圖標
                debugPrint("🎨 發現 iconName，嘗試從 bundle 載入: \(iconName)")
                if let image = UIImage(named: iconName) {
                    let targetSize = CGSize(width: 32, height: 32)
                    view.image = resizeImage(image: image, targetSize: targetSize)
                    debugPrint("   ✅ 成功載入 bundle 圖標: \(iconName)")
                } else {
                    debugPrint("   ❌ 找不到 bundle 圖標: \(iconName)")
                    view.image = UIImage(systemName: "questionmark.circle.fill")?.withTintColor(.gray, renderingMode: .alwaysOriginal)
                }
            } else {
                // 預設圖標
                debugPrint("⚪ 沒有找到任何圖標，使用預設圖標")
                let defaultImage = UIImage(systemName: "mappin.circle.fill")?.withTintColor(.blue, renderingMode: .alwaysOriginal)
                view.image = defaultImage
            }

            // 確保 annotation view 有正確的尺寸
            view.bounds = CGRect(x: 0, y: 0, width: 32, height: 32)
            debugPrint("設定 annotation view 尺寸: \(view.bounds)")

            return view
        }

        private func resizeImage(image: UIImage, targetSize: CGSize) -> UIImage {
            let renderer = UIGraphicsImageRenderer(size: targetSize)
            return renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
        }
        
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let styledPoly = overlay as? StyledMKPolygon {
                let renderer = MKPolygonRenderer(polygon: styledPoly)
                renderer.strokeColor = styledPoly.strokeColor
                renderer.fillColor = styledPoly.fillColor
                renderer.lineWidth = styledPoly.lineWidth
                debugPrint("📐 渲染樣式多邊形 - 邊框: \(styledPoly.strokeColor), 填充: \(styledPoly.fillColor), 寬度: \(styledPoly.lineWidth)")
                return renderer
            } else if let styledPolyline = overlay as? StyledMKPolyline {
                let renderer = MKPolylineRenderer(polyline: styledPolyline)
                renderer.strokeColor = styledPolyline.strokeColor
                renderer.lineWidth = styledPolyline.lineWidth
                debugPrint("📏 渲染樣式線條 - 顏色: \(styledPolyline.strokeColor), 寬度: \(styledPolyline.lineWidth)")
                return renderer
            } else if let poly = overlay as? MKPolygon {
                // 回退到預設樣式
                let renderer = MKPolygonRenderer(polygon: poly)
                renderer.strokeColor = .red
                renderer.fillColor = UIColor.red.withAlphaComponent(0.2)
                renderer.lineWidth = 2
                debugPrint("📐 渲染預設多邊形")
                return renderer
            } else if let polyline = overlay as? MKPolyline {
                // 回退到預設樣式
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = .blue
                renderer.lineWidth = 3
                debugPrint("📏 渲染預設線條")
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
