//
//  KMLMapView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//


import SwiftUI
import MapKit

struct KMLMapView: UIViewRepresentable {
    let kmlURL: URL

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        downloadAndLoadKML(on: mapView)
        return mapView
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, MKMapViewDelegate {
        var parent: KMLMapView
        init(_ parent: KMLMapView) { self.parent = parent }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polygon = overlay as? MKPolygon {
                let renderer = MKPolygonRenderer(polygon: polygon)
                renderer.fillColor = UIColor.red.withAlphaComponent(0.3)
                renderer.strokeColor = UIColor.red
                renderer.lineWidth = 2
                return renderer
            }
            return MKOverlayRenderer()
        }
    }

    private func downloadAndLoadKML(on mapView: MKMapView) {
        let task = URLSession.shared.dataTask(with: kmlURL) { data, response, error in
            guard let data = data, error == nil else {
                print("KML 下載失敗: \(error?.localizedDescription ?? "")")
                return
            }

            DispatchQueue.main.async {
                let parser = KMLParser(data: data)
                parser.parse()
                mapView.addAnnotations(parser.annotations)
                mapView.addOverlays(parser.overlays)
                
                if let overlay = parser.overlays.first {
                    mapView.setVisibleMapRect(
                        overlay.boundingMapRect,
                        edgePadding: .init(top: 50, left: 50, bottom: 50, right: 50),
                        animated: true
                    )
                }
            }
        }
        task.resume()
    }
}