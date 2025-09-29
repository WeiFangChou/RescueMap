//
//  KMLParser.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//


import Foundation
import MapKit

class KMLParser: NSObject, XMLParserDelegate {
    private var data: Data
    
    // 解析結果
    var annotations: [MKPointAnnotation] = []
    var overlays: [MKPolygon] = []
    
    // 內部解析狀態
    private var currentElement = ""
    private var currentCoordinatesString = ""
    private var isPolygon = false
    
    init(data: Data) {
        self.data = data
    }
    
    func parse() {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }
    
    // MARK: - XMLParserDelegate
    
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        
        currentElement = elementName
        if elementName == "Polygon" {
            isPolygon = true
            currentCoordinatesString = ""
        }
        if elementName == "Point" {
            isPolygon = false
            currentCoordinatesString = ""
        }
    }
    
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if currentElement == "coordinates" {
            currentCoordinatesString += string.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        
        if elementName == "coordinates" {
            let coordsArray = parseCoordinates(currentCoordinatesString)
            if isPolygon {
                if !coordsArray.isEmpty {
                    let polygon = MKPolygon(coordinates: coordsArray, count: coordsArray.count)
                    overlays.append(polygon)
                }
            } else {
                if let coord = coordsArray.first {
                    let annotation = MKPointAnnotation()
                    annotation.coordinate = coord
                    annotations.append(annotation)
                }
            }
            currentCoordinatesString = ""
        }
    }
    
    // MARK: - Helper
    private func parseCoordinates(_ string: String) -> [CLLocationCoordinate2D] {
        // KML 格式通常: lon,lat,alt (空格或換行分隔)
        var result: [CLLocationCoordinate2D] = []
        let points = string.components(separatedBy: .whitespacesAndNewlines)
        for point in points {
            let comps = point.components(separatedBy: ",")
            if comps.count >= 2,
               let lon = Double(comps[0]),
               let lat = Double(comps[1]) {
                result.append(CLLocationCoordinate2D(latitude: lat, longitude: lon))
            }
        }
        return result
    }
}
