import CoreLocation
import Foundation

/// One pin on the map. Decoded from the bundled `places.json`:
///
///     { "venue": "...", "center": { "lat": 28.6096, "lng": 77.2437 },
///       "places": [ { "id": "...", "name": "...", "category": "...",
///                     "lat": 0, "lng": 0, "description": "..." } ] }
///
/// `id` may be a string or a number in the source data; both decode to a
/// stable string here. `category` and `description` are optional in
/// practice, so missing values fall back instead of failing the load.
struct Place: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let category: String
    let lat: Double
    let lng: Double
    let description: String
    var detail: String? = nil
    var artist: String? = nil
    var organisation: String? = nil
    var timings: String? = nil
    var dates: String? = nil
    var imageURL: String? = nil
    var officialURL: String? = nil

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    var location: CLLocation {
        CLLocation(latitude: lat, longitude: lng)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, category, lat, lng, description, detail, artist, organisation, timings, dates, imageURL, officialURL
    }

    init(id: String, name: String, category: String, lat: Double, lng: Double, description: String) {
        self.id = id
        self.name = name
        self.category = category
        self.lat = lat
        self.lng = lng
        self.description = description
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let stringID = try? container.decode(String.self, forKey: .id) {
            id = stringID
        } else if let intID = try? container.decode(Int.self, forKey: .id) {
            id = String(intID)
        } else {
            id = UUID().uuidString
        }
        name = try container.decode(String.self, forKey: .name)
        category = try container.decodeIfPresent(String.self, forKey: .category) ?? "Place"
        lat = try container.decode(Double.self, forKey: .lat)
        lng = try container.decode(Double.self, forKey: .lng)
        description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        detail = try container.decodeIfPresent(String.self, forKey: .detail)
        artist = try container.decodeIfPresent(String.self, forKey: .artist)
        organisation = try container.decodeIfPresent(String.self, forKey: .organisation)
        timings = try container.decodeIfPresent(String.self, forKey: .timings)
        dates = try container.decodeIfPresent(String.self, forKey: .dates)
        imageURL = try container.decodeIfPresent(String.self, forKey: .imageURL)
        officialURL = try container.decodeIfPresent(String.self, forKey: .officialURL)
    }
}

/// The whole bundled data file. `venue` may be a plain string or an object
/// with a `name`; both are accepted.
struct VenueData: Codable {
    struct Center: Codable {
        let lat: Double
        let lng: Double

        var coordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: lat, longitude: lng)
        }
    }

    let venueName: String
    let center: Center
    let places: [Place]

    private enum CodingKeys: String, CodingKey {
        case venue, center, places
    }

    private struct VenueObject: Codable {
        let name: String?
    }

    init(venueName: String, center: Center, places: [Place]) {
        self.venueName = venueName
        self.center = center
        self.places = places
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let name = try? container.decode(String.self, forKey: .venue) {
            venueName = name
        } else if let object = try? container.decode(VenueObject.self, forKey: .venue),
                  let name = object.name {
            venueName = name
        } else {
            venueName = "Purana Qila"
        }
        center = try container.decode(Center.self, forKey: .center)
        places = try container.decode([Place].self, forKey: .places)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(venueName, forKey: .venue)
        try container.encode(center, forKey: .center)
        try container.encode(places, forKey: .places)
    }

    /// One walkway polyline from the bundled `walkways.json`, in the same
    /// shape the venue API serves: `{"id": "...", "path": [[lat, lng], ...]}`.
    struct Walkway: Identifiable, Codable {
        let id: String
        let path: [[Double]]

        var coordinates: [CLLocationCoordinate2D] {
            path.compactMap { point in
                guard point.count == 2 else { return nil }
                return CLLocationCoordinate2D(latitude: point[0], longitude: point[1])
            }
        }
    }

    struct WalkwayData: Codable {
        let walkways: [Walkway]
    }

    /// Used only if `places.json` is missing or unreadable at runtime, so the
    /// map still opens on the venue instead of an empty screen.
    static let fallback = VenueData(
        venueName: "Purana Qila",
        center: Center(lat: 28.6096, lng: 77.2437),
        places: [
            Place(
                id: "purana-qila",
                name: "Purana Qila",
                category: "Venue",
                lat: 28.6096,
                lng: 77.2437,
                description: "The venue. Place data could not be loaded, so only the centre pin is shown."
            )
        ]
    )
}

/// A practical amenity near the venue (washroom, food, parking, gate...),
/// from OpenStreetMap; see amenities.json source note. Never invented.
struct Amenity: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let type: String
    let lat: Double
    let lng: Double
    let source: String
    let details: String?
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }
    var label: String {
        switch type {
        case "washroom": return "Washroom"
        case "water": return "Drinking water"
        case "food": return "Food"
        case "parking": return "Parking"
        case "medical": return "Medical"
        case "help": return "Help / tickets"
        case "atm": return "ATM"
        case "gate": return "Gate"
        default: return "Amenity"
        }
    }
    var symbol: String {
        switch type {
        case "washroom": return "toilet.fill"
        case "water": return "drop.fill"
        case "food": return "fork.knife"
        case "parking": return "parkingsign"
        case "medical": return "cross.case.fill"
        case "help": return "info.circle.fill"
        case "atm": return "banknote.fill"
        case "gate": return "door.left.hand.open"
        default: return "mappin"
        }
    }
}
struct AmenityData: Codable { let amenities: [Amenity] }

/// One scheduled programme event at Purana Qila.
struct BiennaleEvent: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let category: String
    let date: String
    let start: String
    let end: String
    var description: String? = nil
    var artist: String? = nil
    var organisation: String? = nil
    var imageURL: String? = nil
    var placeID: String? = nil
    var placeName: String? = nil
    var officialURL: String? = nil

    var startDate: Date? { Self.dateTime(date: date, time: start) }
    var endDate: Date? { Self.dateTime(date: date, time: end) }
    func isLive(now: Date) -> Bool {
        guard let s = startDate, let e = endDate else { return false }
        return now >= s && now < e
    }
    func startsSoon(now: Date) -> Bool {
        guard let s = startDate else { return false }
        return s > now && s.timeIntervalSince(now) <= 3600
    }
    static func dateTime(date: String, time: String) -> Date? {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Kolkata")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: "\(date) \(time)")
    }
    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Kolkata")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
struct EventData: Codable { let events: [BiennaleEvent] }

/// Pure filter logic, unit tested against the bundled data.
enum PlaceFilter {
    static func places(_ places: [Place], category: String?, query: String) -> [Place] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return places.filter { place in
            if let category,
               place.category.trimmingCharacters(in: .whitespaces).lowercased()
                != category.trimmingCharacters(in: .whitespaces).lowercased() {
                return false
            }
            guard !q.isEmpty else { return true }
            return place.name.localizedCaseInsensitiveContains(q)
                || place.category.localizedCaseInsensitiveContains(q)
                || place.description.localizedCaseInsensitiveContains(q)
                || (place.detail?.localizedCaseInsensitiveContains(q) ?? false)
                || (place.artist?.localizedCaseInsensitiveContains(q) ?? false)
        }
    }
    static func amenities(_ amenities: [Amenity], type: String?) -> [Amenity] {
        guard let type else { return amenities }
        return amenities.filter { $0.type.lowercased() == type.lowercased() }
    }
}
