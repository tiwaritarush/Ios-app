import CoreLocation
import MapKit
import SwiftUI

struct PlaceDetailSheet: View {
    let place: Place
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let heading: Double?
    var body: some View { Text(place.name) }
}
func openDirections(name: String, coordinate: CLLocationCoordinate2D) {
    let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
    item.name = name
    item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
}

struct PlaceDetailCard: View {
    let place: Place
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let heading: Double?
    let onClose: () -> Void
    var body: some View { Text(place.name) }
}
