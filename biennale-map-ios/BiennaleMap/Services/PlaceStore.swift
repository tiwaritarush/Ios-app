import Foundation

/// Loads the bundled `places.json`. If the file is missing or malformed the
/// app still opens on the venue centre with a single fallback pin.
final class PlaceStore: ObservableObject {
    @Published private(set) var venueName: String
    @Published private(set) var center: VenueData.Center
    @Published private(set) var places: [Place]
    /// True when the fallback sample is in use, so the UI can say so honestly.
    @Published private(set) var usingFallbackData: Bool
    /// Walkway paths drawn under the pins; empty if walkways.json is absent.
    @Published private(set) var walkways: [VenueData.Walkway] = []

    init(bundle: Bundle = .main) {
        if let url = bundle.url(forResource: "places", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(VenueData.self, from: data),
           !decoded.places.isEmpty {
            venueName = decoded.venueName
            center = decoded.center
            places = decoded.places
            usingFallbackData = false
        } else {
            venueName = VenueData.fallback.venueName
            center = VenueData.fallback.center
            places = VenueData.fallback.places
            usingFallbackData = true
        }
        if let url = bundle.url(forResource: "walkways", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(VenueData.WalkwayData.self, from: data) {
            walkways = decoded.walkways
        }
    }

    /// Distinct categories in first-appearance order, for the filter chips.
    var categories: [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for place in places where seen.insert(place.category).inserted {
            result.append(place.category)
        }
        return result
    }
}
