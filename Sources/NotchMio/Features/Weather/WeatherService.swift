import AppKit
import CoreLocation
import Foundation
import NotchMioCore

/// Current weather from Open-Meteo for a chosen city, or for the Mac's location.
@MainActor
final class WeatherService: NSObject, ObservableObject {
    enum Status: Equatable {
        case idle
        case loading
        case ready
        case needsLocationPermission
        case failed(String)
    }

    @Published private(set) var report: WeatherReport?
    @Published private(set) var placeName: String?
    @Published private(set) var status: Status = .idle

    private var city = ""
    private var unit: TemperatureUnit = .celsius
    private var coordinate: CLLocationCoordinate2D?
    private var locationManager: CLLocationManager?
    private var refreshTask: Task<Void, Never>?

    func configure(city: String, unit: TemperatureUnit) {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != self.city || unit != self.unit { report = nil }
        if trimmed != self.city {
            locationManager?.delegate = nil
            locationManager = nil
            coordinate = nil
            placeName = nil
        }
        self.city = trimmed
        self.unit = unit
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(20 * 60))
            }
        }
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
        locationManager?.delegate = nil
        locationManager = nil
        coordinate = nil
        placeName = nil
        report = nil
        status = .idle
    }

    func refreshNow() {
        guard refreshTask != nil else { return }
        configure(city: city, unit: unit)
    }

    private func refresh() async {
        if coordinate == nil {
            if city.isEmpty {
                requestLocation()
                return
            }
            status = .loading
            do {
                let (data, _) = try await URLSession.shared.data(from: OpenMeteo.geocodingURL(city: city))
                guard !Task.isCancelled else { return }
                guard let place = try OpenMeteo.decodePlace(data) else {
                    status = .failed("City “\(city)” not found")
                    return
                }
                coordinate = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
                placeName = place.name
            } catch {
                guard !Task.isCancelled else { return }
                status = .failed("Weather unavailable")
                return
            }
        }
        guard let coordinate else { return }
        status = report == nil ? .loading : status
        do {
            let url = OpenMeteo.forecastURL(latitude: coordinate.latitude, longitude: coordinate.longitude, unit: unit)
            let (data, _) = try await URLSession.shared.data(from: url)
            guard !Task.isCancelled else { return }
            report = try OpenMeteo.decodeForecast(data, unit: unit)
            status = .ready
        } catch {
            guard !Task.isCancelled else { return }
            status = report == nil ? .failed("Weather unavailable") : .ready
        }
    }

    private func requestLocation() {
        let manager = locationManager ?? CLLocationManager()
        if locationManager == nil {
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyKilometer
            locationManager = manager
        }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            status = report == nil ? .loading : status
            manager.requestLocation()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            status = .needsLocationPermission
        }
    }

    fileprivate func didLocate(_ location: CLLocation) {
        guard city.isEmpty, let manager = locationManager else { return }
        coordinate = location.coordinate
        let managerID = ObjectIdentifier(manager)
        CLGeocoder().reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            let name = placemarks?.first?.locality
            onMain { if self?.locationManager.map(ObjectIdentifier.init) == managerID { self?.placeName = name } }
        }
        guard refreshTask != nil else { return }
        configure(city: city, unit: unit)
    }

    static func openLocationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
            NSWorkspace.shared.open(url)
        }
    }
}

extension WeatherService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        onMain { [weak self] in if self?.locationManager === manager { self?.didLocate(location) } }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        onMain { [weak self] in
            guard let self, self.locationManager === manager, self.report == nil else { return }
            self.status = .failed("Location unavailable")
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onMain { [weak self] in
            guard let self, self.locationManager === manager, self.city.isEmpty, self.coordinate == nil, self.refreshTask != nil else { return }
            self.requestLocation()
        }
    }
}
