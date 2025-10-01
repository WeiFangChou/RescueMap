//
//  LocationManager.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import Foundation
import CoreLocation
import Combine

@MainActor
class LocationManager: NSObject, ObservableObject {
    static let shared = LocationManager()

    private let locationManager = CLLocationManager()

    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var currentLocation: CLLocation?
    @Published var isLocationServicesEnabled: Bool = false

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        // Check location services on background thread
        Task.detached {
            let enabled = CLLocationManager.locationServicesEnabled()
            await MainActor.run {
                self.isLocationServicesEnabled = enabled
            }
        }
        // Don't set authorizationStatus here - let the delegate method handle it
    }

    func requestLocationPermission() {
        guard isLocationServicesEnabled else {
            #if DEBUG
            debugPrint("📍 位置服務未啟用")
            #endif
            return
        }

        locationManager.requestWhenInUseAuthorization()
    }

    func startLocationUpdates() {
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            #if DEBUG
            debugPrint("📍 位置權限未授權")
            #endif
            return
        }

        locationManager.startUpdatingLocation()
    }

    func stopLocationUpdates() {
        locationManager.stopUpdatingLocation()
    }

    var hasLocationPermission: Bool {
        return authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    var canRequestLocation: Bool {
        return authorizationStatus == .notDetermined
    }
}

// MARK: - CLLocationManagerDelegate
extension LocationManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location

        #if DEBUG
        debugPrint("📍 位置更新: \(location.coordinate.latitude), \(location.coordinate.longitude)")
        #endif
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        #if DEBUG
        debugPrint("📍 位置更新失敗: \(error.localizedDescription)")
        #endif
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus

            #if DEBUG
            debugPrint("📍 位置權限狀態變更: \(authorizationStatus.rawValue)")
            #endif

            switch authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                startLocationUpdates()
            case .denied, .restricted:
                stopLocationUpdates()
                currentLocation = nil
            case .notDetermined:
                break
            @unknown default:
                break
            }
        }

        // Update location services status on background thread
        Task.detached {
            let enabled = CLLocationManager.locationServicesEnabled()
            await MainActor.run {
                self.isLocationServicesEnabled = enabled
            }
        }
    }
}