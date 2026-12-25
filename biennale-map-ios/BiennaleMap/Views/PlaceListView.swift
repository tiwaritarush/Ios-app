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


/// Daily programme: Today, Tomorrow, Upcoming, Saved. Star to track,
/// reminder 30 minutes before, mark attended. Tap shows it on the map.
struct EventsView: View {
    let events: [BiennaleEvent]
    let places: [Place]
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let onShowOnMap: (BiennaleEvent) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage("savedEventIDs") private var savedRaw = ""
    @AppStorage("attendedEventIDs") private var attendedRaw = ""
    @State private var showSavedOnly = false
    @State private var detailEvent: BiennaleEvent?

    private var saved: Set<String> { Set(savedRaw.split(separator: ",").map { String($0) }) }
    private var attended: Set<String> { Set(attendedRaw.split(separator: ",").map { String($0) }) }

    private func place(for event: BiennaleEvent) -> Place? {
        if let id = event.placeID { return places.first { $0.id == id } }
        return places.first { $0.name.localizedCaseInsensitiveContains(event.title) }
    }

    private var groups: [(String, [BiennaleEvent])] {
        let now = Date()
        let today = BiennaleEvent.dayString(now)
        let tomorrow = BiennaleEvent.dayString(now.addingTimeInterval(86400))
        var pool = events.filter { $0.date >= today }
        if showSavedOnly { pool = pool.filter { saved.contains($0.id) } }
        pool.sort { ($0.date, $0.start) < ($1.date, $1.start) }
        var result: [(String, [BiennaleEvent])] = []
        let t = pool.filter { $0.date == today }
        if !t.isEmpty { result.append(("Today", t)) }
        let tm = pool.filter { $0.date == tomorrow }
        if !tm.isEmpty { result.append(("Tomorrow", tm)) }
        let upcoming = pool.filter { $0.date > tomorrow }
        // Group upcoming by day, next 14 days of programme.
        var byDay: [String: [BiennaleEvent]] = [:]
        for e in upcoming { byDay[e.date, default: []].append(e) }
        for day in byDay.keys.sorted().prefix(14) {
            result.append((day, byDay[day] ?? []))
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Group {
                if groups.isEmpty {
                    ContentUnavailableView(
                        showSavedOnly ? "No saved events" : "No upcoming events",
                        systemImage: "calendar",
                        description: Text(showSavedOnly
                            ? "Star an event and it will wait for you here."
                            : "The programme refreshes from the Biennale site when you are online."))
                } else {
                    List {
                        ForEach(Array(groups.enumerated()), id: \.offset) { entry in
                            Section(entry.element.0) {
                                ForEach(entry.element.1) { event in
                                    row(event)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.paper)
            .navigationTitle("Events")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(showSavedOnly ? "All" : "Saved") { showSavedOnly.toggle() }
                        .fontWeight(.semibold).foregroundStyle(Color.ember)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold).foregroundStyle(Color.ember)
                }
            }
            .sheet(item: $detailEvent) { event in
                EventDetailSheet(event: event, place: place(for: event),
                                 reference: reference, referenceIsUser: referenceIsUser) {
                    detailEvent = nil
                    dismiss()
                    onShowOnMap(event)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func row(_ event: BiennaleEvent) -> some View {
        let now = Date()
        let p = place(for: event)
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(event.start).font(.subheadline.weight(.bold)).foregroundStyle(Color.ink)
                Text(event.end).font(.caption).foregroundStyle(Color.inkSecondary)
            }.frame(width: 48, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(event.title).font(.body.weight(.medium)).foregroundStyle(Color.ink)
                    if event.isLive(now: now) {
                        Text("LIVE NOW").font(.caption2.weight(.bold)).foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.ember, in: .capsule)
                    } else if event.startsSoon(now: now) {
                        Text("Starting soon").font(.caption2.weight(.bold)).foregroundStyle(Color.ember)
                    }
                }
                Text([event.placeName ?? p?.name ?? "Purana Qila",
                      event.artist].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Color.inkSecondary).lineLimit(2)
                if let p {
                    Text("\(GeoMath.formattedDistance(meters: GeoMath.distanceMeters(from: reference, to: p.coordinate))) \(referenceIsUser ? "away" : "from centre")")
                        .font(.caption.weight(.semibold)).foregroundStyle(Color.patina)
                }
            }
            Spacer()
            VStack(spacing: 8) {
                Button { toggleSaved(event) } label: {
                    Image(systemName: saved.contains(event.id) ? "star.fill" : "star")
                        .foregroundStyle(saved.contains(event.id) ? Color.ember : Color.inkSecondary)
                }.buttonStyle(.plain).accessibilityLabel(saved.contains(event.id) ? "Unsave" : "Save and remind me")
                Button { toggleAttended(event) } label: {
                    Image(systemName: attended.contains(event.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(attended.contains(event.id) ? Color.patina : Color.inkSecondary)
                }.buttonStyle(.plain).accessibilityLabel("Mark attended")
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { detailEvent = event }
        .listRowBackground(Color.paper)
    }

    private func toggleSaved(_ event: BiennaleEvent) {
        var set = saved
        if set.contains(event.id) {
            set.remove(event.id)
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["event-\(event.id)"])
        } else {
            set.insert(event.id)
            scheduleReminder(event)
        }
        savedRaw = set.sorted().joined(separator: ",")
    }

    private func toggleAttended(_ event: BiennaleEvent) {
        var set = attended
        if set.contains(event.id) { set.remove(event.id) } else { set.insert(event.id) }
        attendedRaw = set.sorted().joined(separator: ",")
    }

    private func scheduleReminder(_ event: BiennaleEvent) {
        guard let start = event.startDate else { return }
        let fire = start.addingTimeInterval(-1800)
        guard fire > Date() else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = "Starts at \(event.start) at \(event.placeName ?? "Purana Qila"). 30 minutes to go."
            content.sound = .default
            var comps = Calendar(identifier: .gregorian).dateComponents(
                [.year, .month, .day, .hour, .minute], from: fire)
            comps.timeZone = TimeZone(identifier: "Asia/Kolkata")
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: "event-\(event.id)", content: content, trigger: trigger))
        }
    }
}

struct EventDetailSheet: View {
    let event: BiennaleEvent
    let place: Place?
    let reference: CLLocationCoordinate2D
    let referenceIsUser: Bool
    let onShowOnMap: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var expanded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let imageURL = event.imageURL, let url = URL(string: imageURL) {
                    AsyncImage(url: url) { phase in
                        ZStack {
                            Color.ember.opacity(0.15)
                            if case .success(let image) = phase {
                                image.resizable().scaledToFill()
                            }
                        }
                    }
                    .frame(height: 180).frame(maxWidth: .infinity).clipped()
                    .clipShape(.rect(cornerRadius: 18))
                }
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(event.title).font(.serif(.title2)).foregroundStyle(Color.ink)
                        Text("\(event.date) · \(event.start)–\(event.end)")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ember)
                        Text(event.placeName ?? place?.name ?? "Purana Qila")
                            .font(.subheadline).foregroundStyle(Color.inkSecondary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.caption.weight(.bold))
                            .foregroundStyle(Color.inkSecondary).frame(width: 30, height: 30)
                            .background(Color.hairline.opacity(0.5), in: .circle)
                    }.accessibilityLabel("Close")
                }
                if event.isLive(now: Date()) {
                    Text("LIVE NOW").font(.caption.weight(.bold)).foregroundStyle(.white)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Color.ember, in: .capsule)
                }
                if let artist = event.artist, !artist.isEmpty {
                    Label(artist, systemImage: "person.fill").font(.subheadline).foregroundStyle(Color.ink)
                }
                if let org = event.organisation, !org.isEmpty {
                    Label(org, systemImage: "building.2.fill").font(.subheadline).foregroundStyle(Color.ink)
                }
                if let description = event.description, !description.isEmpty {
                    Text(description).font(.subheadline).foregroundStyle(Color.inkSecondary)
                        .lineLimit(expanded ? nil : 8)
                    if description.count > 480 {
                        Button(expanded ? "Show less" : "Read more") { expanded.toggle() }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ember)
                    }
                }
                if let place {
                    Text("\(GeoMath.formattedDistance(meters: GeoMath.distanceMeters(from: reference, to: place.coordinate))) \(referenceIsUser ? "away" : "from venue centre"), \(GeoMath.walkingMinutes(distanceMeters: GeoMath.distanceMeters(from: reference, to: place.coordinate))) min walk")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                }
                HStack(spacing: 10) {
                    Button(action: onShowOnMap) {
                        Label("Show on map", systemImage: "mappin.and.ellipse")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 48)
                    }.glassEffect(.regular.tint(.ember).interactive(), in: .capsule)
                    if let place {
                        Button { openDirections(name: place.name, coordinate: place.coordinate) } label: {
                            Label("Directions", systemImage: "figure.walk")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                                .frame(maxWidth: .infinity).frame(height: 48)
                        }.glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }.padding(18)
        }.background(Color.paper)
    }
}
