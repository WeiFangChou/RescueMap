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
                    Label(UIConstants.Strings.mapTabTitle, systemImage: UIConstants.SystemImages.mapTab)
                }
#if DEBUG
            DisasterRequestCenterView()
                .tabItem {
                    Label("救災要求", systemImage: "exclamationmark.triangle.fill")
                }


            VolunteerCenterView()
                .tabItem {
                    Label(UIConstants.Strings.volunteerTabTitle, systemImage: UIConstants.SystemImages.volunteerTab)
                }
#endif
            AboutUsView()
                .tabItem {
                    Label(UIConstants.Strings.aboutTabTitle, systemImage: UIConstants.SystemImages.aboutTab)
                }
        }
    }
}

#Preview {
    ContentView()
        
}

