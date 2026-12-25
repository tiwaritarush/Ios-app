import CoreLocation
import MapKit
import SwiftUI
import UIKit

enum FollowMode {
    case free
    case follow
    case followHeading
}

/// The map is the app: full-bleed MapKit, Liquid Glass controls floating
/// over it, and a paper detail card when a pin is tapped. Nothing else on
/// the main screen.
struct ContentView: View {
    @StateObject private var store = PlaceStore()
    @StateObject private var locationManager = LocationManager()

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 28.6096, longitude: 77.2437),
            span: MKCoordinateSpan(latitudeDelta: 0.006, longitudeDelta: 0.006)
        )
    )
    @State private var followMode: FollowMode = .free
    @State private var isSatellite = false
    @State private var selectedPlaceID: String?
    @State private var searchText = ""
    @State private var selectedCategory: String?
    @State private var showingList = false
    @State private var permissionCardDismissed = false
    /// When the camera was last moved by code, so a user pan (which breaks
    /// follow) can be told apart from our own follow updates.
    @State private var lastProgrammaticMove = Date.distantPast
    /// How much pin detail the current zoom earns. With ~39 places in one
    /// fort, labels at every zoom would be soup: clusters when zoomed out,
    /// bare pins mid-zoom, names only up close. Search/filter turns
    /// clustering off so results are never hidden inside a cluster.
    @State private var zoomTier: ZoomTier = .minimal

    enum ZoomTier {
        case clustered
        case minimal
        case detailed

        init(latitudeSpan: Double) {
            if latitudeSpan > 0.006 {
                self = .clustered
            } else if latitudeSpan > 0.0028 {
                self = .minimal
            } else {
                self = .detailed
            }
        }
    }

    private var isFiltering: Bool {
        selectedCategory != nil
            || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var showsClusters: Bool {
        zoomTier == .clustered && !isFiltering && filteredPlaces.count > 12
    }

    struct PlaceCluster: Identifiable {
        let id: String
        let center: CLLocationCoordinate2D
        let count: Int
    }

    /// Grid clustering: bucket pins into cells of roughly 90 m. A cell with
    /// one place renders as that place; larger cells render as a count pin.
    private var clusters: [PlaceCluster] {
        let cell = 0.0009
        var buckets: [String: [Place]] = [:]
        for place in filteredPlaces {
            let row = Int((place.lat / cell).rounded(.down))
            let column = Int((place.lng / cell).rounded(.down))
            buckets["cluster:\(row):\(column)", default: []].append(place)
        }
        return buckets.compactMap { id, members in
            guard members.count > 1 else { return nil }
            let lat = members.map(\.lat).reduce(0, +) / Double(members.count)
            let lng = members.map(\.lng).reduce(0, +) / Double(members.count)
            return PlaceCluster(
                id: id,
                center: CLLocationCoordinate2D(latitude: lat, longitude: lng),
                count: members.count
            )
        }
    }

    /// Places not swallowed by a cluster at the current zoom.
    private var unclusteredPlaces: [Place] {
        guard showsClusters else { return filteredPlaces }
        let cell = 0.0009
        var counts: [String: Int] = [:]
        for place in filteredPlaces {
            let row = Int((place.lat / cell).rounded(.down))
            let column = Int((place.lng / cell).rounded(.down))
            counts["cluster:\(row):\(column)", default: 0] += 1
        }
        return filteredPlaces.filter { place in
            let row = Int((place.lat / cell).rounded(.down))
            let column = Int((place.lng / cell).rounded(.down))
            return counts["cluster:\(row):\(column)"] == 1
        }
    }

    private var filteredPlaces: [Place] {
        store.places.filter { place in
            if let selectedCategory, place.category != selectedCategory {
                return false
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            return place.name.localizedCaseInsensitiveContains(query)
                || place.category.localizedCaseInsensitiveContains(query)
                || place.description.localizedCaseInsensitiveContains(query)
        }
    }

    private var selectedPlace: Place? {
        guard let selectedPlaceID else { return nil }
        return store.places.first { $0.id == selectedPlaceID }
    }

    /// Distances are measured from the user when we have a fix, otherwise
    /// from the venue centre, and the UI says which.
    private var referenceCoordinate: CLLocationCoordinate2D {
        locationManager.location?.coordinate ?? store.center.coordinate
    }

    var body: some View {
        ZStack {
            map
            VStack(spacing: 10) {
                searchBar
                categoryChips
                if store.usingFallbackData {
                    Text("Sample data: places.json could not be loaded")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Color.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassEffect(.regular, in: .capsule)
                }
                Spacer()
                if let selectedPlace {
                    PlaceDetailCard(
                        place: selectedPlace,
                        reference: referenceCoordinate,
                        referenceIsUser: locationManager.location != nil,
                        heading: locationManager.heading,
                        onClose: { selectedPlaceID = nil }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if shouldShowPermissionCard {
                    permissionCard
                }
                bottomControls
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .animation(.snappy, value: selectedPlaceID)
        .sheet(isPresented: $showingList) {
            PlaceListView(
                venueName: store.venueName,
                places: filteredPlaces,
                reference: referenceCoordinate,
                referenceIsUser: locationManager.location != nil
            ) { place in
                showingList = false
                select(place, centerOnMap: true)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .onChange(of: locationManager.location) { _, _ in
            if followMode != .free {
                applyFollow(animated: true)
            }
        }
        .onChange(of: selectedPlaceID) { _, newValue in
            // Tapping a cluster zooms into it instead of opening a card.
            guard let newValue, newValue.hasPrefix("cluster:"),
                  let cluster = clusters.first(where: { $0.id == newValue }) else { return }
            selectedPlaceID = nil
            followMode = .free
            lastProgrammaticMove = Date()
            withAnimation(.easeInOut(duration: 0.5)) {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: cluster.center,
                        span: MKCoordinateSpan(latitudeDelta: 0.0022, longitudeDelta: 0.0022)
                    )
                )
            }
        }
        .onChange(of: locationManager.heading) { _, _ in
            if followMode == .followHeading {
                applyFollow(animated: false)
            }
        }
    }

    // MARK: - Map

    private var map: some View {
        Map(position: $cameraPosition, selection: $selectedPlaceID) {
            // Venue walkways under everything, then a straight guide line
            // from the user to the selected place. Real turn-by-turn is the
            // Apple Maps Directions button on the card.
            ForEach(store.walkways) { walkway in
                MapPolyline(coordinates: walkway.coordinates)
                    .stroke(
                        isSatellite ? Color.white.opacity(0.55) : Color.ink.opacity(0.28),
                        lineWidth: 2
                    )
            }
            if let selectedPlace, let user = locationManager.location {
                MapPolyline(coordinates: [user.coordinate, selectedPlace.coordinate])
                    .stroke(Color.ember, lineWidth: 3)
            }
            UserAnnotation()
            if showsClusters {
                ForEach(clusters) { cluster in
                    Annotation("\(cluster.count) places", coordinate: cluster.center) {
                        ClusterPin(count: cluster.count)
                    }
                    .tag(cluster.id)
                }
            }
            ForEach(unclusteredPlaces) { place in
                Annotation(place.name, coordinate: place.coordinate) {
                    PlacePin(
                        place: place,
                        isSelected: place.id == selectedPlaceID,
                        showsLabel: zoomTier == .detailed || place.id == selectedPlaceID,
                        isCompact: zoomTier != .detailed
                    )
                }
                .tag(place.id)
            }
        }
        .mapStyle(isSatellite ? .imagery(elevation: .flat) : .standard(elevation: .flat))
        .mapControls {
            MapCompass()
        }
        .onMapCameraChange(frequency: .continuous) { context in
            let tier = ZoomTier(latitudeSpan: context.region.span.latitudeDelta)
            if tier != zoomTier {
                zoomTier = tier
            }
            // A deliberate pan away from the user breaks follow, like Apple Maps.
            guard followMode != .free,
                  Date().timeIntervalSince(lastProgrammaticMove) > 1.2,
                  let user = locationManager.location else { return }
            let drift = GeoMath.distanceMeters(from: context.region.center, to: user.coordinate)
            if drift > 120 {
                followMode = .free
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Floating controls

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.inkSecondary)
            TextField("Search \(store.venueName)", text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.inkSecondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .glassEffect(.regular.interactive(), in: .capsule)
        .shadow(color: Color.ink.opacity(0.14), radius: 14, y: 5)
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    chip(title: "All", isSelected: selectedCategory == nil) {
                        selectedCategory = nil
                    }
                    ForEach(store.categories, id: \.self) { category in
                        chip(title: category, isSelected: selectedCategory == category) {
                            selectedCategory = selectedCategory == category ? nil : category
                        }
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
        }
    }

    private func chip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Color.white : Color.ink)
                .padding(.horizontal, 14)
                .frame(height: 36)
        }
        .glassEffect(
            isSelected ? .regular.tint(.ember).interactive() : .regular.interactive(),
            in: .capsule
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var bottomControls: some View {
        HStack(alignment: .bottom) {
            Button {
                showingList = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "list.bullet")
                    Text("Places")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 18)
                .frame(height: 52)
            }
            .glassEffect(.regular.interactive(), in: .capsule)
            .shadow(color: Color.ink.opacity(0.14), radius: 14, y: 5)
            .accessibilityLabel("Show places list, nearest first")

            Spacer()

            VStack(spacing: 10) {
                roundGlassButton(
                    systemName: isSatellite ? "map.fill" : "globe.americas.fill",
                    label: isSatellite ? "Show standard map" : "Show satellite map",
                    isActive: isSatellite
                ) {
                    isSatellite.toggle()
                }
                roundGlassButton(
                    systemName: followIcon,
                    label: followLabel,
                    isActive: followMode != .free
                ) {
                    cycleFollowMode()
                }
            }
        }
    }

    private func roundGlassButton(
        systemName: String,
        label: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isActive ? Color.white : Color.ink)
                .frame(width: 52, height: 52)
        }
        .glassEffect(
            isActive ? .regular.tint(.ember).interactive() : .regular.interactive(),
            in: .circle
        )
        .shadow(color: Color.ink.opacity(0.16), radius: 14, y: 6)
        .accessibilityLabel(label)
    }

    private var followIcon: String {
        switch followMode {
        case .free: return "location"
        case .follow: return "location.fill"
        case .followHeading: return "location.north.line.fill"
        }
    }

    private var followLabel: String {
        switch followMode {
        case .free: return "Centre on my location"
        case .follow: return "Following my location. Tap for heading-up."
        case .followHeading: return "Heading-up. Tap to stop following."
        }
    }

    // MARK: - Permission

    private var shouldShowPermissionCard: Bool {
        !permissionCardDismissed && !locationManager.isAuthorized
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text("See where you are in the venue")
                    .font(.serif(.headline))
                    .foregroundStyle(Color.ink)
                Spacer()
                Button {
                    permissionCardDismissed = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.inkSecondary)
                }
                .accessibilityLabel("Dismiss")
            }
            Text("Allow location while using the app and the map will show your position and heading, sort places by distance from you, and point you the right way. Your location never leaves this phone.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
            Button {
                if locationManager.isDenied {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } else {
                    locationManager.requestPermission()
                }
            } label: {
                Text(locationManager.isDenied ? "Open Settings" : "Allow location")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(Color.ember, in: .capsule)
            }
        }
        .padding(16)
        .background(Color.surface, in: .rect(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.hairline, lineWidth: 1)
        )
        .shadow(color: Color.ink.opacity(0.14), radius: 16, y: 6)
    }

    // MARK: - Actions

    private func select(_ place: Place, centerOnMap: Bool) {
        selectedPlaceID = place.id
        if centerOnMap {
            followMode = .free
            lastProgrammaticMove = Date()
            withAnimation {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: place.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.0035, longitudeDelta: 0.0035)
                    )
                )
            }
        }
    }

    /// Recenter cycles free -> follow -> heading-up -> free, like Apple Maps.
    private func cycleFollowMode() {
        if !locationManager.isAuthorized {
            permissionCardDismissed = false
            locationManager.requestPermission()
            return
        }
        switch followMode {
        case .free:
            followMode = .follow
        case .follow:
            followMode = .followHeading
        case .followHeading:
            followMode = .free
            return
        }
        applyFollow(animated: true)
    }

    private func applyFollow(animated: Bool) {
        guard let user = locationManager.location else { return }
        lastProgrammaticMove = Date()
        let update = {
            switch followMode {
            case .free:
                break
            case .follow:
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: user.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.004, longitudeDelta: 0.004)
                    )
                )
            case .followHeading:
                cameraPosition = .camera(
                    MapCamera(
                        centerCoordinate: user.coordinate,
                        distance: 550,
                        heading: locationManager.heading ?? 0,
                        pitch: 0
                    )
                )
            }
        }
        if animated {
            withAnimation(.easeInOut(duration: 0.6)) { update() }
        } else {
            update()
        }
    }
}

/// Category pin: coloured disc, white symbol, paper name label underneath
/// when the zoom is close enough for labels to stay readable.
struct PlacePin: View {
    let place: Place
    let isSelected: Bool
    var showsLabel = true
    var isCompact = false

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(CategoryStyle.color(for: place.category))
                Image(systemName: CategoryStyle.symbol(for: place.category))
                    .font(.system(size: isCompact ? 11 : 13, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            .frame(width: isCompact ? 26 : 32, height: isCompact ? 26 : 32)
            .overlay(
                Circle().stroke(Color.white, lineWidth: 2)
            )
            .shadow(color: Color.ink.opacity(0.3), radius: 4, y: 2)
            .scaleEffect(isSelected ? 1.3 : 1)

            if showsLabel {
                Text(place.name)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.paper.opacity(0.88), in: .capsule)
            }
        }
        .animation(.snappy, value: isSelected)
        .accessibilityLabel("\(place.name), \(place.category)")
    }
}

/// Count pin for a cluster of places; tapping zooms into the group.
struct ClusterPin: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(Color.paper)
            .frame(width: 38, height: 38)
            .background(Color.ink, in: .circle)
            .overlay(Circle().stroke(Color.ember, lineWidth: 2.5))
            .shadow(color: Color.ink.opacity(0.3), radius: 5, y: 2)
            .accessibilityLabel("\(count) places. Tap to zoom in.")
    }
}
