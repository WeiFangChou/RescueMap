//
//  MapView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import MapKit



struct MapView: View {
    
    @Namespace private var mapNamespace
    
    let center = CLLocationCoordinate2D(latitude: 23.68870, longitude: 121.40948)
    
    // 偏移量
    let deltaLat = 0.036
    let deltaLon = 0.0393

    var body: some View {
        NavigationStack{
//            Map(
//                position:
//                        .constant(
//                            .region(
//                                .init(
//                                    center: .init(
//                                        latitude: 23.68870,
//                                        longitude: 121.40948),
//                                    latitudinalMeters: 5000,
//                                    longitudinalMeters: 5000
//                                )
//                            )
//                        ),
//                bounds: .none,
//                interactionModes: .all,
//                scope: mapNamespace
//            ) {
//                MapPolygon(
//                                MKPolygon(coordinates: [
//                                    CLLocationCoordinate2D(latitude: center.latitude + deltaLat, longitude: center.longitude - deltaLon),
//                                    CLLocationCoordinate2D(latitude: center.latitude + deltaLat, longitude: center.longitude),
//                                    CLLocationCoordinate2D(latitude: center.latitude, longitude: center.longitude),
//                                    CLLocationCoordinate2D(latitude: center.latitude, longitude: center.longitude - deltaLon)
//                                ], count: 4)
//                            )
//                            .stroke(.red, lineWidth: 2)
//                            .foregroundStyle(.red.opacity(0.2))
//            }
//            .toolbar {
//                ToolbarItem(id: "Add", placement: .topBarLeading) {
//                    Label("123", systemImage: "bell")
//                }
//                ToolbarItem(id: "Add1", placement: .primaryAction) {
//                    Label("132", systemImage: "plus")
//                }
//            }
            
            if let url = URL(string: "https://raw.githubusercontent.com/WeiFangChou/RescueMap/refs/heads/dev/googlemap.kmz") {
                      KMLMapView(kmlURL: url)
                          .edgesIgnoringSafeArea(.all)
            } else {
                Text("KML URL 錯誤")
            }
        }
    }
}

#Preview {
    MapView()
        
}


