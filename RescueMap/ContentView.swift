//
//  ContentView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import SwiftUI
import SwiftData
import MapKit

struct ContentView: View {


    var body: some View { 
        TabView {
            MapView()
                .tabItem {
                    Label("地圖", systemImage: "map")
                }
#if DEBUG
            VolunteerCenterView()
                .tabItem {
                    Label("志工中心", systemImage: "person.3")
                }
#endif
            AboutUsView()
                .tabItem {
                    Label("關於我們", systemImage: "info.circle")
                }
        }
    }
}

#Preview {
    ContentView()
        
}

