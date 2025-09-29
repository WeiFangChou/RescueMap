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
            
        }
    }
}

#Preview {
    ContentView()
        
}

