//
//  LocationService.swift
//  HelpDeskCommunity
//
//  Created on Feb 12, 2026.
//

import Foundation
import CoreLocation
import Combine

@MainActor
class LocationService: NSObject, ObservableObject {
    @Published var currentLocation: CLLocation?
    @Published var locationString: String?
    /// Parts of the last reverse-geocoded place (used for "Near you" in Circles).
    @Published var placeCity: String?
    @Published var placeRegion: String?
    @Published var placeCountryCode: String?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var errorMessage: String?

    private let locationManager = CLLocationManager()
    private var cancellables = Set<AnyCancellable>()
    private var geocodeTask: Task<Void, Never>?
    private var isGeocoding = false

    private var lastGeocodedLocation: CLLocation?
    private var lastGeocodeDate: Date?

    /// Apple reverse-geocoding is capped at ~50 requests/minute; stay well under that.
    private let minGeocodeInterval: TimeInterval = 60
    /// City/state labels rarely change unless the user moves a meaningful distance.
    private let minGeocodeDistanceMeters: CLLocationDistance = 500

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 50
        checkAuthorizationStatus()
    }

    func checkAuthorizationStatus() {
        authorizationStatus = locationManager.authorizationStatus
    }

    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
    }

    func startLocationUpdates() {
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            requestLocationPermission()
            return
        }

        locationManager.startUpdatingLocation()
    }

    func stopLocationUpdates() {
        locationManager.stopUpdatingLocation()
    }

    func getLocationString(from location: CLLocation) async -> String? {
        if let cached = cachedLocationString(for: location) {
            return cached
        }

        await performReverseGeocode(for: location)
        return locationString
    }

    private func handleLocationUpdate(_ location: CLLocation) {
        currentLocation = location

        guard shouldReverseGeocode(for: location) else { return }

        geocodeTask?.cancel()
        geocodeTask = Task {
            await performReverseGeocode(for: location)
        }
    }

    private func cachedLocationString(for location: CLLocation) -> String? {
        guard let locationString,
              let lastGeocodedLocation,
              location.distance(from: lastGeocodedLocation) < minGeocodeDistanceMeters else {
            return nil
        }
        return locationString
    }

    private func shouldReverseGeocode(for location: CLLocation) -> Bool {
        if isGeocoding { return false }

        guard let lastGeocodedLocation, let lastGeocodeDate else {
            return true
        }

        let elapsed = Date().timeIntervalSince(lastGeocodeDate)
        let moved = location.distance(from: lastGeocodedLocation)

        return elapsed >= minGeocodeInterval && moved >= minGeocodeDistanceMeters
    }

    private func performReverseGeocode(for location: CLLocation) async {
        isGeocoding = true
        defer { isGeocoding = false }

        guard !Task.isCancelled else { return }

        let geocoder = CLGeocoder()

        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            guard !Task.isCancelled else { return }

            if let placemark = placemarks.first {
                locationString = formattedPlacemark(placemark)
                placeCity = placemark.locality
                placeRegion = placemark.administrativeArea
                placeCountryCode = placemark.isoCountryCode
                lastGeocodedLocation = location
                lastGeocodeDate = Date()
            }
        } catch {
            guard !Task.isCancelled else { return }

            let nsError = error as NSError
            if nsError.domain == "GEOErrorDomain", nsError.code == -3 {
                // Rate limited — back off and keep using the last cached label.
                lastGeocodeDate = Date()
                #if DEBUG
                print("[LocationService] reverse geocode throttled; using cached location label")
                #endif
                return
            }

            #if DEBUG
            print("[LocationService] reverse geocode failed: \(error.localizedDescription)")
            #endif
        }
    }

    private func formattedPlacemark(_ placemark: CLPlacemark) -> String {
        var components: [String] = []

        if let city = placemark.locality {
            components.append(city)
        }
        if let state = placemark.administrativeArea {
            components.append(state)
        }
        if let country = placemark.country {
            components.append(country)
        }

        return components.joined(separator: ", ")
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }

        Task { @MainActor in
            self.handleLocationUpdate(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.errorMessage = "Location error: \(error.localizedDescription)"
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = manager.authorizationStatus

            if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
                startLocationUpdates()
            }
        }
    }
}
