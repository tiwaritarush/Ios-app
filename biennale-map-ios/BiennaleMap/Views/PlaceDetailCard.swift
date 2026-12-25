import CoreLocation
import MapKit
import SwiftUI

/// Rich detail sheet for a tapped place: hero image, what it is, who made
/// it, timings, how far and which way from live GPS, directions, official
/// page. Only real fields from the Biennale programme are shown.
struct PlaceDetailSheet: View {
    let place: Place
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let heading: Double?
    @State private var expanded = false
    @Environment(\.dismiss) private var dismiss

    private var distance: Double { GeoMath.distanceMeters(from: reference, to: place.coordinate) }
    private var bearing: Double { GeoMath.bearingDegrees(from: reference, to: place.coordinate) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let imageURL = place.imageURL, let url = URL(string: imageURL) {
                    AsyncImage(url: url) { phase in
                        ZStack {
                            heroPlaceholder
                            if case .success(let image) = phase {
                                image.resizable().scaledToFill()
                            }
                        }
                    }
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(.rect(cornerRadius: 18))
                }
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(place.name).font(.serif(.title2)).foregroundStyle(Color.ink)
                        Text(place.category.uppercased())
                            .font(.caption2.weight(.bold)).tracking(0.8)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(CategoryStyle.color(for: place.category), in: .capsule)
                    }
                    Spacer()
                    closeButton
                }
                if let artist = place.artist, !artist.isEmpty {
                    metaRow(icon: "person.fill", text: artist)
                }
                if let org = place.organisation, !org.isEmpty {
                    metaRow(icon: "building.2.fill", text: org)
                }
                if let timings = place.timings {
                    metaRow(icon: "clock.fill", text: timings + (place.dates.map { " · \($0)" } ?? ""))
                }
                if let detail = place.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.subheadline).foregroundStyle(Color.inkSecondary)
                        .lineLimit(expanded ? nil : 7)
                    if detail.count > 420 {
                        Button(expanded ? "Show less" : "Read more") { expanded.toggle() }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ember)
                    }
                } else if !place.description.isEmpty, place.description != place.name {
                    Text(place.description).font(.subheadline).foregroundStyle(Color.inkSecondary)
                }
                Divider()
                HStack(spacing: 14) {
                    bearingArrow
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(GeoMath.formattedDistance(meters: distance)) \(referenceIsUser ? "away" : "from venue centre")")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                        Text("\(GeoMath.walkingMinutes(distanceMeters: distance)) min walk, heading \(GeoMath.cardinalDirection(forBearing: bearing))")
                            .font(.caption).foregroundStyle(Color.inkSecondary)
                    }
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button { openDirections(name: place.name, coordinate: place.coordinate) } label: {
                        Label("Directions", systemImage: "figure.walk")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 48)
                    }
                    .glassEffect(.regular.tint(.ember).interactive(), in: .capsule)
                    if let official = place.officialURL, let url = URL(string: official) {
                        Link(destination: url) {
                            Label("Official page", systemImage: "arrow.up.right")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                                .frame(maxWidth: .infinity).frame(height: 48)
                        }
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }
            .padding(18)
        }
        .background(Color.paper)
    }

    private var heroPlaceholder: some View {
        ZStack {
            CategoryStyle.color(for: place.category).opacity(0.18)
            Image(systemName: CategoryStyle.symbol(for: place.category))
                .font(.system(size: 34)).foregroundStyle(CategoryStyle.color(for: place.category))
        }
    }
    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark").font(.caption.weight(.bold))
                .foregroundStyle(Color.inkSecondary).frame(width: 30, height: 30)
                .background(Color.hairline.opacity(0.5), in: .circle)
        }.accessibilityLabel("Close")
    }
    private func metaRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).font(.caption).foregroundStyle(Color.ember).frame(width: 16)
            Text(text).font(.subheadline).foregroundStyle(Color.ink)
        }
    }
    private var bearingArrow: some View {
        ZStack {
            Circle().fill(Color.surface).overlay(Circle().stroke(Color.hairline, lineWidth: 1))
            Image(systemName: "arrow.up").font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.ember)
                .rotationEffect(.degrees(bearing - (heading ?? 0)))
                .animation(.easeOut(duration: 0.25), value: heading)
        }.frame(width: 44, height: 44)
    }
}

/// Amenity detail: name, type, source, distance, directions.
struct AmenityDetailSheet: View {
    let amenity: Amenity
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    @Environment(\.dismiss) private var dismiss
    private var distance: Double { GeoMath.distanceMeters(from: reference, to: amenity.coordinate) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle().fill(Color.patina)
                    Image(systemName: amenity.symbol).foregroundStyle(.white)
                }.frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(amenity.name).font(.serif(.title3)).foregroundStyle(Color.ink)
                    Text(amenity.label.uppercased()).font(.caption2.weight(.bold)).tracking(0.8)
                        .foregroundStyle(Color.inkSecondary)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold))
                        .foregroundStyle(Color.inkSecondary).frame(width: 30, height: 30)
                        .background(Color.hairline.opacity(0.5), in: .circle)
                }.accessibilityLabel("Close")
            }
            if let details = amenity.details, !details.isEmpty {
                Text(details).font(.subheadline).foregroundStyle(Color.inkSecondary)
            }
            Text("Source: \(amenity.source). Check on site, locations can change.")
                .font(.caption).foregroundStyle(Color.inkSecondary)
            Text("\(GeoMath.formattedDistance(meters: distance)) \(referenceIsUser ? "away" : "from venue centre"), \(GeoMath.walkingMinutes(distanceMeters: distance)) min walk")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
            Button { openDirections(name: amenity.name, coordinate: amenity.coordinate) } label: {
                Label("Directions", systemImage: "figure.walk")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 48)
            }
            .glassEffect(.regular.tint(.ember).interactive(), in: .capsule)
            Spacer()
        }
        .padding(18)
        .background(Color.paper)
    }
}

func openDirections(name: String, coordinate: CLLocationCoordinate2D) {
    let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
    item.name = name
    item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
}
