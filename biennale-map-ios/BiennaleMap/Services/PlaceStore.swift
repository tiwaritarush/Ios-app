import Foundation
final class PlaceStore: ObservableObject {
    @Published var venueName = "Purana Qila"
    @Published var center = VenueData.Center(lat: 28.6096, lng: 77.2437)
    @Published var places: [Place] = []
    @Published var usingFallbackData = false
    @Published var walkways: [VenueData.Walkway] = []
    @Published var amenities: [Amenity] = []
    @Published var events: [BiennaleEvent] = []
    var categories: [String] { [] }
}
