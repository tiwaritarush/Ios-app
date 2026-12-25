import CoreLocation
import MapKit
import SwiftUI

/// Bottom sheet card for a tapped pin: name, category, description, how far
/// and how long the walk is, a bearing arrow that turns with the compass,
/// and walking directions in Apple Maps.
struct PlaceDetailCard: View {
    let place: Place
    /// Where distance is measured from: the user, or the venue centre.
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    /// Compass heading in degrees, nil when unavailable.
    let heading: Double?
    let onClose: () -> Void

    private var distance: Double {
        GeoMath.distanceMeters(from: reference, to: place.coordinate)
    }

    private var bearing: Double {
        GeoMath.bearingDegrees(from: reference, to: place.coordinate)
    }

    /// Arrow rotation relative to the way the phone is pointing; without a
    /// compass heading it points along the absolute bearing (north up).
    private var arrowRotation: Double {
        bearing - (heading ?? 0)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle().fill(CategoryStyle.color(for: place.category))
                    Image(systemName: CategoryStyle.symbol(for: place.category))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.white)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.serif(.title3))
                        .foregroundStyle(Color.ink)
                    Text(place.category.uppercased())
                        .font(.caption2.weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(Color.inkSecondary)
                }

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.inkSecondary)
                        .frame(width: 30, height: 30)
                        .background(Color.hairline.opacity(0.5), in: .circle)
                }
                .accessibilityLabel("Close")
            }

            if !place.description.isEmpty {
                Text(place.description)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 14) {
                bearingArrow
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(GeoMath.formattedDistance(meters: distance)) \(referenceIsUser ? "away" : "from venue centre")")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.ink)
                    Text("\(GeoMath.walkingMinutes(distanceMeters: distance)) min walk, heading \(GeoMath.cardinalDirection(forBearing: bearing))")
                        .font(.caption)
                        .foregroundStyle(Color.inkSecondary)
                }
                Spacer()
                directionsButton
            }
        }
        .padding(16)
        .background(Color.surface, in: .rect(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(Color.hairline, lineWidth: 1)
        )
        .shadow(color: Color.ink.opacity(0.16), radius: 18, y: 7)
    }

    private var bearingArrow: some View {
        ZStack {
            Circle()
                .fill(Color.paper)
                .overlay(Circle().stroke(Color.hairline, lineWidth: 1))
            Image(systemName: "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.ember)
                .rotationEffect(.degrees(arrowRotation))
                .animation(.easeOut(duration: 0.25), value: arrowRotation)
        }
        .frame(width: 44, height: 44)
        .accessibilityLabel("Direction \(GeoMath.cardinalDirection(forBearing: bearing))")
    }

    private var directionsButton: some View {
        Button {
            openWalkingDirections()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "figure.walk")
                Text("Directions")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .frame(height: 44)
        }
        .glassEffect(.regular.tint(.ember).interactive(), in: .capsule)
        .accessibilityLabel("Walking directions to \(place.name) in Apple Maps")
    }

    private func openWalkingDirections() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
        item.name = place.name
        item.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking
        ])
    }
}
