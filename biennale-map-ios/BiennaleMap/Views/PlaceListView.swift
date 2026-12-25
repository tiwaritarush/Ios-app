import CoreLocation
import SwiftUI
import UserNotifications

/// Every place matching the current search and filter, nearest first.
struct PlaceListView: View {
    let venueName: String
    let places: [Place]
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let onSelect: (Place) -> Void

    @Environment(\.dismiss) private var dismiss

    private var sortedPlaces: [Place] {
        places.sorted {
            GeoMath.distanceMeters(from: reference, to: $0.coordinate)
                < GeoMath.distanceMeters(from: reference, to: $1.coordinate)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if sortedPlaces.isEmpty {
                    ContentUnavailableView(
                        "No places match",
                        systemImage: "magnifyingglass",
                        description: Text("Try a different search or category.")
                    )
                } else {
                    List(sortedPlaces) { place in
                        Button {
                            onSelect(place)
                        } label: {
                            row(for: place)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.paper)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.paper)
            .navigationTitle(venueName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(referenceIsUser ? "Nearest to you first" : "Nearest to venue centre first")
                        .font(.caption)
                        .foregroundStyle(Color.inkSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.ember)
                }
            }
        }
    }

    private func row(for place: Place) -> some View {
        let distance = GeoMath.distanceMeters(from: reference, to: place.coordinate)
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(CategoryStyle.color(for: place.category))
                Image(systemName: CategoryStyle.symbol(for: place.category))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(place.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.ink)
                Text(place.category)
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(GeoMath.formattedDistance(meters: distance))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Text("\(GeoMath.walkingMinutes(distanceMeters: distance)) min walk")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityLabel("\(place.name), \(place.category), \(GeoMath.formattedDistance(meters: distance)) away")
    }
}



struct EventsView: View {
    let events: [BiennaleEvent]
    let places: [Place]
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let onShowOnMap: (BiennaleEvent) -> Void
    var body: some View { Text("Events") }
}
