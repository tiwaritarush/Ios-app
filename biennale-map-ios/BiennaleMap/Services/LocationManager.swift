import CoreLocation
import Foundation

/// Live location and heading at best accuracy, for walking around a venue.
/// Updates start immediately; if permission has not been decided yet the
/// system prompt is requested on launch, with the copy in Info.plist under
/// NSLocationWhenInUseUsageDescription.
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var location: CLLocation?
    /// Degrees clockwise from north, nil until the compass reports.
    @Published private(set) var heading: Double?
    @Published private(set) var authorizationStatus: CLAuthorizationStatus

    private let manager = CLLocationManager()

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 1
        manager.headingFilter = 1
        manager.pausesLocationUpdatesAutomatically = false
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        start()
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    var isDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    func requestPermission() {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        start()
    }

    private func start() {
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
    }

    // MARK: - CLLocationManagerDelegate
    // Callbacks arrive on the run loop the manager was created on (the main
    // one); hop to the main queue anyway before touching published state.

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0 else { return }
        DispatchQueue.main.async { self.location = latest }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard value >= 0 else { return }
        DispatchQueue.main.async { self.heading = value }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        DispatchQueue.main.async {
            self.authorizationStatus = status
            if self.isAuthorized {
                self.start()
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Transient failures (no fix yet, indoors) are normal while walking;
        // the map keeps the last known location and the venue centre.
    }
}
