import CoreLocation
import Foundation

/// Small, pure helpers for distance, bearing, and walking time. Kept free of
/// UI so they can be unit tested directly.
enum GeoMath {
    /// Straight-line distance in metres.
    static func distanceMeters(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let start = CLLocation(latitude: from.latitude, longitude: from.longitude)
        let end = CLLocation(latitude: to.latitude, longitude: to.longitude)
        return start.distance(from: end)
    }

    /// Initial bearing from `from` to `to`, in degrees clockwise from north,
    /// normalised to 0..<360.
    static func bearingDegrees(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let deltaLng = (to.longitude - from.longitude) * .pi / 180

        let y = sin(deltaLng) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLng)
        let degrees = atan2(y, x) * 180 / .pi
        return (degrees + 360).truncatingRemainder(dividingBy: 360)
    }

    /// Eight-point compass label for a bearing, e.g. "NE".
    static func cardinalDirection(forBearing bearing: Double) -> String {
        let points = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let normalised = (bearing + 360).truncatingRemainder(dividingBy: 360)
        let index = Int((normalised + 22.5) / 45) % 8
        return points[index]
    }

    /// Rough walking time at 4.8 km/h (80 m per minute), at least a minute.
    static func walkingMinutes(distanceMeters: Double) -> Int {
        max(1, Int((distanceMeters / 80).rounded(.up)))
    }

    /// "240 m" under a kilometre, "1.2 km" above it.
    static func formattedDistance(meters: Double) -> String {
        if meters < 1000 {
            return "\(Int(meters.rounded())) m"
        }
        return String(format: "%.1f km", meters / 1000)
    }
}
