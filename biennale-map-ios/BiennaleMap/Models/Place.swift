import CoreLocation
import Foundation
struct Place: Identifiable, Hashable, Codable {
    let id: String; let name: String; let category: String
    let lat: Double; let lng: Double; let description: String
    var detail: String? = nil; var artist: String? = nil; var organisation: String? = nil
    var timings: String? = nil; var dates: String? = nil; var imageURL: String? = nil; var officialURL: String? = nil
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }
}
struct VenueData: Codable {
    struct Center: Codable { let lat: Double; let lng: Double
        var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) } }
    let venueName: String; let center: Center; let places: [Place]
    struct Walkway: Identifiable, Codable { let id: String; let path: [[Double]]
        var coordinates: [CLLocationCoordinate2D] { path.compactMap { $0.count == 2 ? .init(latitude: $0[0], longitude: $0[1]) : nil } } }
    struct WalkwayData: Codable { let walkways: [Walkway] }
    static let fallback = VenueData(venueName: "Purana Qila", center: .init(lat: 28.6096, lng: 77.2437), places: [])
    enum CodingKeys: String, CodingKey { case venue, center, places }
    init(venueName: String, center: Center, places: [Place]) { self.venueName = venueName; self.center = center; self.places = places }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        venueName = (try? c.decode(String.self, forKey: .venue)) ?? "Purana Qila"
        center = try c.decode(Center.self, forKey: .center)
        places = try c.decode([Place].self, forKey: .places)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(venueName, forKey: .venue); try c.encode(center, forKey: .center); try c.encode(places, forKey: .places)
    }
}
struct Amenity: Identifiable, Hashable, Codable {
    let id: String; let name: String; let type: String; let lat: Double; let lng: Double
    let source: String; let details: String?
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }
    var label: String { type }; var symbol: String { "mappin" }
}
struct AmenityData: Codable { let amenities: [Amenity] }
struct BiennaleEvent: Identifiable, Hashable, Codable {
    let id: String; let title: String; let category: String; let date: String; let start: String; let end: String
    var description: String? = nil; var artist: String? = nil; var organisation: String? = nil
    var imageURL: String? = nil; var placeID: String? = nil; var placeName: String? = nil; var officialURL: String? = nil
}
struct EventData: Codable { let events: [BiennaleEvent] }
