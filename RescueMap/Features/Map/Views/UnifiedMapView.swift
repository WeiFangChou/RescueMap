//
//  UnifiedMapView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import MapKit
import UIKit

// MARK: - Unified Map View
struct UnifiedMapView: UIViewRepresentable {
    var kmlAnnotations: [KMLPlacemarkAnnotation]
    var disasterRequestAnnotations: [DisasterRequestAnnotation]
    var volunteerAnnotations: [VolunteerAnnotation]
    var overlays: [StyledMKPolygon]
    var polylines: [StyledMKPolyline]

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator

        // 添加所有標記
        map.addAnnotations(kmlAnnotations)
        map.addAnnotations(disasterRequestAnnotations)
        map.addAnnotations(volunteerAnnotations)
        map.addOverlays(overlays)
        map.addOverlays(polylines)

        // 設定地圖顯示區域
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if let mapRect = self.calculateMapRect() {
                let padding = UIEdgeInsets(top: 80, left: 80, bottom: 80, right: 80)
                map.setVisibleMapRect(mapRect, edgePadding: padding, animated: true)
                #if DEBUG
                debugPrint("🗺️ 自動縮放地圖以包含所有內容")
                #endif
            } else {
                #if DEBUG
                debugPrint("🗺️ 沒有內容可顯示，設定預設台灣視圖")
                #endif
                let taiwanCenter = CLLocationCoordinate2D(latitude: 23.8, longitude: 121.0)
                let region = MKCoordinateRegion(center: taiwanCenter, latitudinalMeters: 400000, longitudinalMeters: 400000)
                map.setRegion(region, animated: true)
            }
        }

        return map
    }

    private func calculateMapRect() -> MKMapRect? {
        var mapRect = MKMapRect.null

        // 所有標記類型
        let allAnnotations: [MKAnnotation] = kmlAnnotations + disasterRequestAnnotations + volunteerAnnotations

        for annotation in allAnnotations {
            let point = MKMapPoint(annotation.coordinate)
            let annotationRect = MKMapRect(x: point.x, y: point.y, width: 0, height: 0)
            mapRect = mapRect.union(annotationRect)
        }

        // 線條和多邊形
        for polyline in polylines {
            mapRect = mapRect.union(polyline.boundingMapRect)
        }

        for polygon in overlays {
            mapRect = mapRect.union(polygon.boundingMapRect)
        }

        if mapRect.isNull {
            return nil
        }

        // 確保最小顯示範圍
        let minSize: Double = 1000
        if mapRect.size.width < minSize {
            let centerX = mapRect.midX
            mapRect = MKMapRect(x: centerX - minSize/2, y: mapRect.minY, width: minSize, height: mapRect.size.height)
        }
        if mapRect.size.height < minSize {
            let centerY = mapRect.midY
            mapRect = MKMapRect(x: mapRect.minX, y: centerY - minSize/2, width: mapRect.size.width, height: minSize)
        }

        #if DEBUG
        debugPrint("📍 計算地圖範圍: KML \(kmlAnnotations.count), 災害要求 \(disasterRequestAnnotations.count), 志工 \(volunteerAnnotations.count)")
        #endif
        return mapRect
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // 更精確的數據比較，避免不必要的更新
        let shouldUpdate = shouldUpdateMapContent(mapView: uiView)

        if !shouldUpdate {
            return
        }

        // 智能更新策略：只更新有變化的部分
        updateMapAnnotations(mapView: uiView)
        updateMapOverlays(mapView: uiView)

        #if DEBUG
        debugPrint("地圖更新: KML \(kmlAnnotations.count), 災害要求 \(disasterRequestAnnotations.count), 志工 \(volunteerAnnotations.count)")
        #endif

        // 延遲自動縮放，避免頻繁調整
        scheduleMapRegionUpdate(mapView: uiView, context: context)
    }

    private func shouldUpdateMapContent(mapView: MKMapView) -> Bool {
        let currentAnnotationsCount = mapView.annotations.count
        let currentOverlaysCount = mapView.overlays.count
        let newAnnotationsCount = kmlAnnotations.count + disasterRequestAnnotations.count + volunteerAnnotations.count
        let newOverlaysCount = overlays.count + polylines.count

        // 如果數量有變化，需要更新
        if currentAnnotationsCount != newAnnotationsCount || currentOverlaysCount != newOverlaysCount {
            return true
        }

        // 如果沒有內容，不需要更新
        if newAnnotationsCount == 0 && newOverlaysCount == 0 {
            return false
        }

        // TODO: 可以添加更精細的內容比較邏輯
        return false
    }

    private func updateMapAnnotations(mapView: MKMapView) {
        // 清除並重新添加標記
        mapView.removeAnnotations(mapView.annotations)
        mapView.addAnnotations(kmlAnnotations)
        mapView.addAnnotations(disasterRequestAnnotations)
        mapView.addAnnotations(volunteerAnnotations)
    }

    private func updateMapOverlays(mapView: MKMapView) {
        // 清除並重新添加覆蓋層
        mapView.removeOverlays(mapView.overlays)
        mapView.addOverlays(overlays)
        mapView.addOverlays(polylines)
    }

    private let regionUpdateInterval: TimeInterval = 1.0 // 最短 1 秒間隔

    private func scheduleMapRegionUpdate(mapView: MKMapView, context: Context) {
        let now = Date()

        // 使用 Coordinator 來管理狀態，避免在 struct 中修改屬性
        if let lastUpdate = context.coordinator.lastRegionUpdateTime,
           now.timeIntervalSince(lastUpdate) < regionUpdateInterval {
            return
        }

        context.coordinator.lastRegionUpdateTime = now

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if let mapRect = self.calculateMapRect() {
                let padding = UIEdgeInsets(top: 80, left: 80, bottom: 80, right: 80)
                mapView.setVisibleMapRect(mapRect, edgePadding: padding, animated: true)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    // MARK: - Coordinator
    class Coordinator: NSObject, MKMapViewDelegate {
        var parent: UnifiedMapView
        var lastRegionUpdateTime: Date?

        init(_ parent: UnifiedMapView) {
            self.parent = parent
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            // KML 標記
            if let kmlAnnotation = annotation as? KMLPlacemarkAnnotation {
                return createKMLAnnotationView(mapView: mapView, annotation: kmlAnnotation)
            }

            // 災害要求標記
            if let disasterAnnotation = annotation as? DisasterRequestAnnotation {
                return createDisasterRequestAnnotationView(mapView: mapView, annotation: disasterAnnotation)
            }

            // 志工標記
            if let volunteerAnnotation = annotation as? VolunteerAnnotation {
                return createVolunteerAnnotationView(mapView: mapView, annotation: volunteerAnnotation)
            }

            return nil
        }

        // MARK: - KML 標記視圖
        private func createKMLAnnotationView(mapView: MKMapView, annotation: KMLPlacemarkAnnotation) -> MKAnnotationView? {
            let identifier = "KMLAnnotation"
            var annotationView = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? OptimizedAsyncAnnotationView

            if annotationView == nil {
                annotationView = OptimizedAsyncAnnotationView(annotation: annotation, reuseIdentifier: identifier)
            } else {
                annotationView?.annotation = annotation
            }

            guard let view = annotationView else { return nil }

            // 處理 KML 圖標載入（使用優化的載入方法）
            view.configureIcon(iconURL: annotation.iconURL, iconName: annotation.iconName)

            // 配置資訊按鈕（只有在有描述時才顯示）
            let hasDescription = annotation.descriptionText != nil && !annotation.descriptionText!.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            view.configureInfoButton(hasDescription: hasDescription)

            return view
        }

        // MARK: - 災害要求標記視圖
        private func createDisasterRequestAnnotationView(mapView: MKMapView, annotation: DisasterRequestAnnotation) -> MKAnnotationView? {
            let identifier = "DisasterRequestAnnotation"
            var annotationView = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)

            if annotationView == nil {
                annotationView = MKAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                annotationView?.canShowCallout = true
                annotationView?.frame = CGRect(x: 0, y: 0, width: 40, height: 40)
                annotationView?.centerOffset = CGPoint(x: 0, y: -20)
            } else {
                annotationView?.annotation = annotation
            }

            guard let view = annotationView else { return nil }

            // 根據優先級設置圖標
            let iconName: String
            let color: UIColor

            switch annotation.request.priority {
            case .emergency:
                iconName = "exclamationmark.triangle.fill"
                color = .systemRed
            case .urgent:
                iconName = "exclamationmark.circle.fill"
                color = .systemOrange
            case .normal:
                iconName = "info.circle.fill"
                color = .systemBlue
            }

            view.image = UIImage(systemName: iconName)?.withTintColor(color, renderingMode: .alwaysOriginal)

            // 添加詳細資訊按鈕
            let detailButton = UIButton(type: .detailDisclosure)
            detailButton.tintColor = color
            view.rightCalloutAccessoryView = detailButton

            return view
        }

        // MARK: - 志工標記視圖
        private func createVolunteerAnnotationView(mapView: MKMapView, annotation: VolunteerAnnotation) -> MKAnnotationView? {
            let identifier = "VolunteerAnnotation"
            var annotationView = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)

            if annotationView == nil {
                annotationView = MKAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                annotationView?.canShowCallout = true
                annotationView?.frame = CGRect(x: 0, y: 0, width: 36, height: 36)
                annotationView?.centerOffset = CGPoint(x: 0, y: -18)
            } else {
                annotationView?.annotation = annotation
            }

            guard let view = annotationView else { return nil }

            // 根據志工狀態設置圖標
            let color = annotation.volunteer.isActive ? UIColor.systemGreen : UIColor.systemGray
            view.image = UIImage(systemName: "person.2.circle.fill")?.withTintColor(color, renderingMode: .alwaysOriginal)

            // 添加資訊按鈕
            let infoButton = UIButton(type: .detailDisclosure)
            infoButton.tintColor = color
            view.rightCalloutAccessoryView = infoButton

            return view
        }

        // MARK: - 覆蓋層渲染
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let styledPoly = overlay as? StyledMKPolygon {
                let renderer = MKPolygonRenderer(polygon: styledPoly)
                renderer.strokeColor = styledPoly.strokeColor
                renderer.fillColor = styledPoly.fillColor
                renderer.lineWidth = styledPoly.lineWidth
                return renderer
            } else if let styledPolyline = overlay as? StyledMKPolyline {
                let renderer = MKPolylineRenderer(polyline: styledPolyline)
                renderer.strokeColor = styledPolyline.strokeColor
                renderer.lineWidth = styledPolyline.lineWidth
                return renderer
            } else if let poly = overlay as? MKPolygon {
                let renderer = MKPolygonRenderer(polygon: poly)
                renderer.strokeColor = .red
                renderer.fillColor = UIColor.red.withAlphaComponent(0.2)
                renderer.lineWidth = 2
                return renderer
            } else if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = .blue
                renderer.lineWidth = 3
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        // MARK: - 標記點擊處理
        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
            guard let annotation = view.annotation else { return }

            if let kmlAnnotation = annotation as? KMLPlacemarkAnnotation {
                // 處理 KML 標記詳細資訊
                #if DEBUG
                debugPrint("📍 點擊 KML 標記: \(kmlAnnotation.title ?? "無標題")")
                #endif
                showKMLAnnotationDescription(annotation: kmlAnnotation, sourceView: control)

            } else if let disasterAnnotation = annotation as? DisasterRequestAnnotation {
                // 處理災害要求詳細資訊
                #if DEBUG
                debugPrint("🆘 點擊災害要求: \(disasterAnnotation.request.title)")
                #endif
                // TODO: 導航到災害要求詳細頁面

            } else if let volunteerAnnotation = annotation as? VolunteerAnnotation {
                // 處理志工資訊
                #if DEBUG
                debugPrint("👥 點擊志工: \(volunteerAnnotation.volunteer.name)")
                #endif
                // TODO: 顯示志工公開資訊
            }
        }

        // MARK: - KML 標記描述顯示
        private func showKMLAnnotationDescription(annotation: KMLPlacemarkAnnotation, sourceView: UIView) {
            guard let description = annotation.descriptionText,
                  !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return
            }

            // 查找當前的 view controller
            guard let viewController = findViewController(from: sourceView) else { return }

            let alert = UIAlertController(
                title: annotation.title ?? "標記資訊",
                message: description,
                preferredStyle: .alert
            )

            alert.addAction(UIAlertAction(title: "確定", style: .default))

            viewController.present(alert, animated: true)
        }

        // MARK: - 輔助方法：查找 View Controller
        private func findViewController(from view: UIView) -> UIViewController? {
            var responder: UIResponder? = view
            while responder != nil {
                if let viewController = responder as? UIViewController {
                    return viewController
                }
                responder = responder?.next
            }
            return nil
        }

        // MARK: - 輔助方法
        private func resizeImage(image: UIImage, targetSize: CGSize) -> UIImage {
            let renderer = UIGraphicsImageRenderer(size: targetSize)
            return renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
        }
    }
}
