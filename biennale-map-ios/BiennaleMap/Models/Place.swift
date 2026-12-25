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
