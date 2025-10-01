//
//  KMLParser.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//


import Foundation
import MapKit

// MARK: - Annotation
class KMLPlacemarkAnnotation: MKPointAnnotation {
    var iconName: String?
    var iconURL: URL?
    var category: AnnotationCategory = .unknown
    var tags: [String] = []
    var descriptionText: String?

    // 根據 iconName 自動推斷分類
    func inferCategory() {
        guard let iconName = iconName?.lowercased() else { return }

        if iconName.contains("hospital") || iconName.contains("medical") || iconName.contains("clinic") {
            category = .medical
        } else if iconName.contains("fire") || iconName.contains("emergency") || iconName.contains("rescue") {
            category = .emergency
        } else if iconName.contains("school") || iconName.contains("education") {
            category = .education
        } else if iconName.contains("food") || iconName.contains("restaurant") || iconName.contains("kitchen") {
            category = .food
        } else if iconName.contains("shelter") || iconName.contains("accommodation") || iconName.contains("hotel") {
            category = .shelter
        } else if iconName.contains("transport") || iconName.contains("bus") || iconName.contains("train") {
            category = .transport
        } else if iconName.contains("supply") || iconName.contains("warehouse") || iconName.contains("storage") {
            category = .supply
        } else {
            category = .other
        }
    }
}

// MARK: - Annotation Category
enum AnnotationCategory: String, CaseIterable, Identifiable {
    case medical = "醫療"
    case emergency = "緊急救援"
    case education = "教育"
    case food = "食物供應"
    case shelter = "避難所"
    case transport = "交通"
    case supply = "物資"
    case other = "其他"
    case unknown = "未分類"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .medical:
            return "cross.fill"
        case .emergency:
            return "flame.fill"
        case .education:
            return "building.fill"
        case .food:
            return "fork.knife"
        case .shelter:
            return "house.fill"
        case .transport:
            return "bus.fill"
        case .supply:
            return "shippingbox.fill"
        case .other:
            return "mappin"
        case .unknown:
            return "questionmark.circle"
        }
    }

    var color: String {
        switch self {
        case .medical:
            return "red"
        case .emergency:
            return "orange"
        case .education:
            return "blue"
        case .food:
            return "green"
        case .shelter:
            return "purple"
        case .transport:
            return "cyan"
        case .supply:
            return "brown"
        case .other:
            return "gray"
        case .unknown:
            return "secondary"
        }
    }
}

// MARK: - Styled Overlays
class StyledMKPolyline: MKPolyline {
    var strokeColor: UIColor = .blue
    var lineWidth: CGFloat = 3.0
}

class StyledMKPolygon: MKPolygon {
    var strokeColor: UIColor = .red
    var fillColor: UIColor = UIColor.red.withAlphaComponent(0.2)
    var lineWidth: CGFloat = 2.0
}

// MARK: - Style Data Structures
struct LineStyle {
    var color: UIColor
    var width: CGFloat
}

struct PolyStyle {
    var color: UIColor
    var fill: Bool
    var outline: Bool
}

// MARK: - KML Parser
class KMLParser: NSObject, XMLParserDelegate {
    private var data: Data
    var annotations: [KMLPlacemarkAnnotation] = []
    var overlays: [StyledMKPolygon] = []
    var polylines: [StyledMKPolyline] = []
    var kmzLoader: KMZLoader? // 用於本地 icon

    // XML Parser 狀態
    private var currentElement = ""
    private var currentCoordinatesString = ""
    private var isPolygon = false
    private var isLineString = false
    
    private var styleIconMap: [String: String] = [:]
    private var styleMapNormalMap: [String: String] = [:]
    private var lineStyleMap: [String: LineStyle] = [:]
    private var polyStyleMap: [String: PolyStyle] = [:]
    private var currentStyleId: String?
    private var insideIconStyle = false
    private var insideStyleMap = false
    private var insideLineStyle = false
    private var insidePolyStyle = false
    private var currentPairKey: String?
    
    private var currentPlacemarkStyleUrl: String?
    private var currentPlacemarkName: String?
    private var currentPlacemarkDescription: String?
    
    init(data: Data, kmzLoader: KMZLoader? = nil) {
        self.data = data
        self.kmzLoader = kmzLoader
    }
    
    func parse() {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()

        // 解析完成後的總結
        debugPrint("🎨 KML 解析完成總結:")
        debugPrint("   找到 \(annotations.count) 個標記")
        debugPrint("   找到 \(overlays.count) 個多邊形")
        debugPrint("   找到 \(polylines.count) 個線條")
        debugPrint("   樣式映射表 (styleIconMap): \(styleIconMap.count) 個")
        for (key, value) in styleIconMap.sorted(by: { $0.key < $1.key }) {
            debugPrint("     \(key) -> \(value)")
        }
        debugPrint("   StyleMap 映射表 (styleMapNormalMap): \(styleMapNormalMap.count) 個")
        for (key, value) in styleMapNormalMap.sorted(by: { $0.key < $1.key }) {
            debugPrint("     \(key) -> \(value)")
        }
        debugPrint("   線條樣式映射表 (lineStyleMap): \(lineStyleMap.count) 個")
        for (key, value) in lineStyleMap.sorted(by: { $0.key < $1.key }) {
            debugPrint("     \(key) -> 顏色: \(value.color), 寬度: \(value.width)")
        }
        debugPrint("   多邊形樣式映射表 (polyStyleMap): \(polyStyleMap.count) 個")
        for (key, value) in polyStyleMap.sorted(by: { $0.key < $1.key }) {
            debugPrint("     \(key) -> 顏色: \(value.color), 填充: \(value.fill), 邊框: \(value.outline)")
        }
    }
    
    // MARK: XMLParserDelegate
    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String : String] = [:]) {
        currentElement = elementName
        if elementName == "Polygon" {
            isPolygon = true
            isLineString = false
            currentCoordinatesString = ""
            debugPrint("🔶 開始解析 Polygon")
        }
        if elementName == "LineString" {
            isPolygon = false
            isLineString = true
            currentCoordinatesString = ""
            debugPrint("📏 開始解析 LineString")
        }
        if elementName == "Point" {
            isPolygon = false
            isLineString = false
            currentCoordinatesString = ""
            debugPrint("📍 開始解析 Point")
        }
        if elementName == "Style", let id = attributeDict["id"] { currentStyleId = id }
        if elementName == "IconStyle" { insideIconStyle = true }
        if elementName == "LineStyle" { insideLineStyle = true }
        if elementName == "PolyStyle" { insidePolyStyle = true }
        if elementName == "StyleMap", let id = attributeDict["id"] { currentStyleId = id; insideStyleMap = true }
        if elementName == "Pair" { currentPairKey = nil }
        if elementName == "Placemark" {
            currentPlacemarkStyleUrl = nil
            currentPlacemarkName = nil
            currentPlacemarkDescription = nil
            debugPrint("🆕 開始解析新的 Placemark")
        }
    }
    
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if currentElement == "coordinates" { currentCoordinatesString += trimmed }
        
        if insideIconStyle && currentElement == "href" && !trimmed.isEmpty, let styleId = currentStyleId {
            styleIconMap[styleId] = trimmed
            debugPrint("📝 解析到圖標樣式: \(styleId) -> \(trimmed)")
        }

        // 解析 LineStyle
        if insideLineStyle && !trimmed.isEmpty, let styleId = currentStyleId {
            if currentElement == "color" {
                let color = parseKMLColor(trimmed)
                var lineStyle = lineStyleMap[styleId] ?? LineStyle(color: .blue, width: 1.0)
                lineStyle = LineStyle(color: color, width: lineStyle.width)
                lineStyleMap[styleId] = lineStyle
                debugPrint("🖌️ 解析到線條顏色: \(styleId) -> \(trimmed)")
            } else if currentElement == "width" {
                if let width = Double(trimmed) {
                    var lineStyle = lineStyleMap[styleId] ?? LineStyle(color: .blue, width: 1.0)
                    lineStyle = LineStyle(color: lineStyle.color, width: CGFloat(width))
                    lineStyleMap[styleId] = lineStyle
                    debugPrint("📏 解析到線條寬度: \(styleId) -> \(width)")
                }
            }
        }

        // 解析 PolyStyle
        if insidePolyStyle && !trimmed.isEmpty, let styleId = currentStyleId {
            if currentElement == "color" {
                let color = parseKMLColor(trimmed)
                var polyStyle = polyStyleMap[styleId] ?? PolyStyle(color: .red, fill: true, outline: true)
                polyStyle = PolyStyle(color: color, fill: polyStyle.fill, outline: polyStyle.outline)
                polyStyleMap[styleId] = polyStyle
                debugPrint("🎨 解析到多邊形顏色: \(styleId) -> \(trimmed)")
            } else if currentElement == "fill" {
                let fill = trimmed == "1"
                var polyStyle = polyStyleMap[styleId] ?? PolyStyle(color: .red, fill: true, outline: true)
                polyStyle = PolyStyle(color: polyStyle.color, fill: fill, outline: polyStyle.outline)
                polyStyleMap[styleId] = polyStyle
                debugPrint("🔲 解析到多邊形填充: \(styleId) -> \(fill)")
            } else if currentElement == "outline" {
                let outline = trimmed == "1"
                var polyStyle = polyStyleMap[styleId] ?? PolyStyle(color: .red, fill: true, outline: true)
                polyStyle = PolyStyle(color: polyStyle.color, fill: polyStyle.fill, outline: outline)
                polyStyleMap[styleId] = polyStyle
                debugPrint("🔳 解析到多邊形邊框: \(styleId) -> \(outline)")
            }
        }
        
        if insideStyleMap {
            if currentElement == "key" && !trimmed.isEmpty {
                currentPairKey = trimmed
                debugPrint("   StyleMap key: \(trimmed)")
            }
            if currentElement == "styleUrl" && !trimmed.isEmpty {
                debugPrint("   StyleMap styleUrl: \(trimmed), key: \(currentPairKey ?? "nil"), mapId: \(currentStyleId ?? "nil")")
                if let key = currentPairKey, key == "normal", let mapId = currentStyleId {
                    let cleaned = trimmed.replacingOccurrences(of: "#", with: "")
                    styleMapNormalMap[mapId] = cleaned
                    debugPrint("   ✅ 建立 StyleMap 映射: \(mapId) -> \(cleaned)")
                } else {
                    debugPrint("   ❌ StyleMap 條件不符合")
                }
            }
        }
        
        if currentElement == "name" { currentPlacemarkName = (currentPlacemarkName ?? "") + trimmed }
        if currentElement == "description" { currentPlacemarkDescription = (currentPlacemarkDescription ?? "") + trimmed }
        if currentElement == "styleUrl" && !trimmed.isEmpty {
            currentPlacemarkStyleUrl = trimmed
            debugPrint("   📎 Placemark styleUrl 設定: \(trimmed)")
        }
    }
    
    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        
        if elementName == "coordinates" {
            let coordsArray = parseCoordinates(currentCoordinatesString)
            if isPolygon {
                if !coordsArray.isEmpty {
                    let styledPolygon = StyledMKPolygon(coordinates: coordsArray, count: coordsArray.count)
                    applyPolygonStyle(to: styledPolygon, styleUrl: currentPlacemarkStyleUrl)
                    overlays.append(styledPolygon)
                    debugPrint("✅ 建立 Polygon，座標數: \(coordsArray.count)")
                }
            } else if isLineString {
                if !coordsArray.isEmpty {
                    let styledPolyline = StyledMKPolyline(coordinates: coordsArray, count: coordsArray.count)
                    applyPolylineStyle(to: styledPolyline, styleUrl: currentPlacemarkStyleUrl)
                    polylines.append(styledPolyline)
                    debugPrint("✅ 建立 LineString，座標數: \(coordsArray.count)")
                }
            } else if let coord = coordsArray.first {
                let annotation = KMLPlacemarkAnnotation()
                annotation.coordinate = coord
                annotation.title = currentPlacemarkName
                annotation.subtitle = currentPlacemarkDescription?.replacingOccurrences(of: "<br>", with: "\n")
                annotation.descriptionText = currentPlacemarkDescription

                if let styleUrl = currentPlacemarkStyleUrl {
                    let cleaned = styleUrl.replacingOccurrences(of: "#", with: "")
                    debugPrint("處理 styleUrl: \(styleUrl) -> \(cleaned)")

                    if let normalStyle = styleMapNormalMap[cleaned],
                       let href = styleIconMap[normalStyle] {
                        debugPrint("找到 StyleMap 路徑: \(cleaned) -> \(normalStyle) -> \(href)")
                        setAnnotationIcon(annotation: annotation, href: href)
                    } else if let href = styleIconMap[cleaned] {
                        debugPrint("找到直接 Style 路徑: \(cleaned) -> \(href)")
                        setAnnotationIcon(annotation: annotation, href: href)
                    } else {
                        debugPrint("找不到圖標：styleUrl=\(cleaned)")
                        debugPrint("可用的 StyleMaps: \(styleMapNormalMap.keys.sorted())")
                        debugPrint("可用的 Styles: \(styleIconMap.keys.sorted())")
                    }
                } else {
                    debugPrint("Placemark 沒有 styleUrl")
                }

                // 推斷分類
                annotation.inferCategory()
                debugPrint("📍 標記分類: \(annotation.title ?? "無標題") -> \(annotation.category.rawValue)")

                annotations.append(annotation)
            }
            currentCoordinatesString = ""
        }
        
        if elementName == "Style" {
            currentStyleId = nil
            insideIconStyle = false
            insideLineStyle = false
            insidePolyStyle = false
        }
        if elementName == "StyleMap" { currentStyleId = nil; insideStyleMap = false }
        if elementName == "IconStyle" { insideIconStyle = false }
        if elementName == "LineStyle" { insideLineStyle = false }
        if elementName == "PolyStyle" { insidePolyStyle = false }
        if elementName == "Pair" { currentPairKey = nil }
        if elementName == "Placemark" {
            // 重置 Placemark 相關變數
            currentPlacemarkStyleUrl = nil
            currentPlacemarkName = nil
            currentPlacemarkDescription = nil
            debugPrint("📍 Placemark 結束，重置變數")
        }
    }
    
    private func parseCoordinates(_ string: String) -> [CLLocationCoordinate2D] {
        var result: [CLLocationCoordinate2D] = []
        let points = string.components(separatedBy: CharacterSet.whitespacesAndNewlines).filter { !$0.isEmpty }
        for point in points {
            let comps = point.components(separatedBy: ",")
            if comps.count >= 2, let lon = Double(comps[0]), let lat = Double(comps[1]) {
                result.append(CLLocationCoordinate2D(latitude: lat, longitude: lon))
            }
        }
        return result
    }
    
    private func setAnnotationIcon(annotation: KMLPlacemarkAnnotation, href: String) {
        debugPrint("🎯 setAnnotationIcon 被調用，href: \(href)")

        if href.lowercased().starts(with: "http") {
            annotation.iconURL = URL(string: href)
            debugPrint("  ✅ 設定為遠端 URL: \(href)")
        } else if let localURL = kmzLoader?.localFileURL(for: href) {
            annotation.iconURL = localURL
            debugPrint("  ✅ 設定為本地 URL: \(localURL)")
        } else {
            annotation.iconName = href
            debugPrint("  ⚠️ 設定為 iconName（本地圖標不存在）: \(href)")
        }

        debugPrint("  📍 最終設定 - iconURL: \(annotation.iconURL?.absoluteString ?? "nil"), iconName: \(annotation.iconName ?? "nil")")
    }

    // MARK: - 輔助方法
    private func parseKMLColor(_ kmlColor: String) -> UIColor {
        // KML 顏色格式是 AABBGGRR (Alpha, Blue, Green, Red)
        // 需要轉換為 iOS 的 RRGGBBAA
        var color = kmlColor
        if color.hasPrefix("#") {
            color = String(color.dropFirst())
        }

        guard color.count == 8 else {
            debugPrint("⚠️ 無效的顏色格式: \(kmlColor)")
            return .black
        }

        let alpha = String(color.prefix(2))
        let blue = String(color.dropFirst(2).prefix(2))
        let green = String(color.dropFirst(4).prefix(2))
        let red = String(color.dropFirst(6).prefix(2))

        guard let a = UInt8(alpha, radix: 16),
              let r = UInt8(red, radix: 16),
              let g = UInt8(green, radix: 16),
              let b = UInt8(blue, radix: 16) else {
            debugPrint("⚠️ 顏色解析失敗: \(kmlColor)")
            return .black
        }

        let uiColor = UIColor(red: CGFloat(r)/255.0,
                             green: CGFloat(g)/255.0,
                             blue: CGFloat(b)/255.0,
                             alpha: CGFloat(a)/255.0)

        debugPrint("🎨 顏色轉換: \(kmlColor) -> RGBA(\(r),\(g),\(b),\(a))")
        return uiColor
    }

    private func applyPolylineStyle(to polyline: StyledMKPolyline, styleUrl: String?) {
        guard let styleUrl = styleUrl else {
            debugPrint("📏 Polyline 沒有樣式，使用預設值")
            return
        }

        let cleaned = styleUrl.replacingOccurrences(of: "#", with: "")
        debugPrint("🎯 套用 Polyline 樣式: \(cleaned)")

        // 嘗試通過 StyleMap 找到樣式
        if let normalStyle = styleMapNormalMap[cleaned],
           let lineStyle = lineStyleMap[normalStyle] {
            polyline.strokeColor = lineStyle.color
            polyline.lineWidth = lineStyle.width
            debugPrint("✅ 套用 StyleMap Polyline 樣式: \(cleaned) -> \(normalStyle)")
        } else if let lineStyle = lineStyleMap[cleaned] {
            polyline.strokeColor = lineStyle.color
            polyline.lineWidth = lineStyle.width
            debugPrint("✅ 套用直接 Polyline 樣式: \(cleaned)")
        } else {
            debugPrint("❌ 找不到 Polyline 樣式: \(cleaned)")
        }
    }

    private func applyPolygonStyle(to polygon: StyledMKPolygon, styleUrl: String?) {
        guard let styleUrl = styleUrl else {
            debugPrint("📐 Polygon 沒有樣式，使用預設值")
            return
        }

        let cleaned = styleUrl.replacingOccurrences(of: "#", with: "")
        debugPrint("🎯 套用 Polygon 樣式: \(cleaned)")

        // 嘗試通過 StyleMap 找到樣式
        if let normalStyle = styleMapNormalMap[cleaned] {
            // 可能有 LineStyle 和 PolyStyle
            if let lineStyle = lineStyleMap[normalStyle] {
                polygon.strokeColor = lineStyle.color
                polygon.lineWidth = lineStyle.width
                debugPrint("✅ 套用 StyleMap Polygon LineStyle: \(cleaned) -> \(normalStyle)")
            }
            if let polyStyle = polyStyleMap[normalStyle] {
                polygon.fillColor = polyStyle.color
                debugPrint("✅ 套用 StyleMap Polygon PolyStyle: \(cleaned) -> \(normalStyle)")
            }
        } else {
            // 直接樣式
            if let lineStyle = lineStyleMap[cleaned] {
                polygon.strokeColor = lineStyle.color
                polygon.lineWidth = lineStyle.width
                debugPrint("✅ 套用直接 Polygon LineStyle: \(cleaned)")
            }
            if let polyStyle = polyStyleMap[cleaned] {
                polygon.fillColor = polyStyle.color
                debugPrint("✅ 套用直接 Polygon PolyStyle: \(cleaned)")
            }
        }

        if lineStyleMap[cleaned] == nil && polyStyleMap[cleaned] == nil &&
           (styleMapNormalMap[cleaned] == nil ||
            (lineStyleMap[styleMapNormalMap[cleaned]!] == nil && polyStyleMap[styleMapNormalMap[cleaned]!] == nil)) {
            debugPrint("❌ 找不到 Polygon 樣式: \(cleaned)")
        }
    }
}
