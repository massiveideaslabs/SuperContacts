import Foundation
import CoreLocation
import MapKit

@MainActor
class LocationService: NSObject, ObservableObject {
    @Published var currentLocation: CLLocationCoordinate2D?
    @Published var currentPlaceName: String?      // Reverse-geocoded address
    @Published var nearbyPlaceName: String?        // Nearest business/venue name
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var errorMessage: String?
    @Published var isLocating: Bool = false
    
    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    
    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = locationManager.authorizationStatus
    }
    
    func requestPermission() {
        locationManager.requestWhenInUseAuthorization()
    }
    
    func getCurrentLocation() {
        isLocating = true
        errorMessage = nil
        nearbyPlaceName = nil
        currentPlaceName = nil
        locationManager.requestLocation()
    }
    
    /// Search for the nearest business/point of interest at the given coordinates
    func searchNearbyPlace(latitude: Double, longitude: Double) async -> String? {
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "restaurant bar cafe store shop venue hotel gym"
        request.region = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 100,
            longitudinalMeters: 100
        )
        
        do {
            let search = MKLocalSearch(request: request)
            let response = try await search.start()
            
            // Find the closest result
            let userLocation = CLLocation(latitude: latitude, longitude: longitude)
            let closest = response.mapItems
                .sorted { a, b in
                    let distA = a.placemark.location?.distance(from: userLocation) ?? Double.greatestFiniteMagnitude
                    let distB = b.placemark.location?.distance(from: userLocation) ?? Double.greatestFiniteMagnitude
                    return distA < distB
                }
                .first
            
            if let item = closest,
               let distance = item.placemark.location?.distance(from: userLocation),
               distance < 200 { // Only use if within 200 meters
                return item.name
            }
        } catch {
            print("Nearby search error: \(error.localizedDescription)")
        }
        
        // Fallback: try a broader POI search
        let poiRequest = MKLocalPointsOfInterestRequest(center: coordinate, radius: 100)
        do {
            let search = MKLocalSearch(request: poiRequest)
            let response = try await search.start()
            let userLocation = CLLocation(latitude: latitude, longitude: longitude)
            if let closest = response.mapItems.first,
               let distance = closest.placemark.location?.distance(from: userLocation),
               distance < 200 {
                return closest.name
            }
        } catch {
            print("POI search error: \(error.localizedDescription)")
        }
        
        return nil
    }
    
    func reverseGeocode(latitude: Double, longitude: Double) async -> String? {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                return formatPlacemark(placemark)
            }
        } catch {
            print("Geocoding error: \(error.localizedDescription)")
        }
        return nil
    }
    
    func geocodeAddress(_ address: String) async -> CLLocationCoordinate2D? {
        do {
            let placemarks = try await geocoder.geocodeAddressString(address)
            return placemarks.first?.location?.coordinate
        } catch {
            print("Geocoding error: \(error.localizedDescription)")
            return nil
        }
    }
    
    private func formatPlacemark(_ placemark: CLPlacemark) -> String {
        var components: [String] = []
        if let name = placemark.name {
            components.append(name)
        }
        if let city = placemark.locality {
            if !components.contains(city) {
                components.append(city)
            }
        }
        if let state = placemark.administrativeArea {
            components.append(state)
        }
        return components.joined(separator: ", ")
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            currentLocation = location.coordinate
            isLocating = false
            
            // Auto reverse-geocode for address
            if let name = await reverseGeocode(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude) {
                currentPlaceName = name
            }
            
            // Auto search for nearby business/venue
            if let venue = await searchNearbyPlace(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude) {
                nearbyPlaceName = venue
            }
        }
    }
    
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            errorMessage = "Location error: \(error.localizedDescription)"
            isLocating = false
        }
    }
    
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus
        }
    }
}
