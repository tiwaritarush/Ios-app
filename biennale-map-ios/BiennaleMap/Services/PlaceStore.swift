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
    @Published var amenities: [Amenity] = []
    @Published var events: [BiennaleEvent] = []

    init(bundle: Bundle = Bundle(for: PlaceStore.self)) {
        if let url = Self.resourceURL("places", preferred: bundle),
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
        loadExtras(bundle: bundle)
        if let url = Self.resourceURL("walkways", preferred: bundle),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(VenueData.WalkwayData.self, from: data) {
            walkways = decoded.walkways
        }
    }


    /// Bundled JSON lives in the app bundle; in unit tests the preferred
    /// bundle can differ, so search the usual candidates before giving up.
    static func resourceURL(_ name: String, preferred: Bundle) -> URL? {
        let candidates = [preferred, .main, Bundle(for: PlaceStore.self)] + Bundle.allBundles
        for candidate in candidates {
            if let url = candidate.url(forResource: name, withExtension: "json") {
                return url
            }
        }
        return nil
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

extension PlaceStore {
    func loadExtras(bundle: Bundle = Bundle(for: PlaceStore.self)) {
        if let url = Self.resourceURL("amenities", preferred: bundle),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(AmenityData.self, from: data) {
            amenities = decoded.amenities
        }
        if let url = Self.resourceURL("events", preferred: bundle),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(EventData.self, from: data) {
            events = decoded.events
        }
    }

    /// Refresh the programme from the public Biennale API; bundled
    /// events.json stays as the offline fallback if this fails.
    @MainActor func refreshEvents() async {
        let urlString = "https://indiabiennale.culture.gov.in/booking-api/api/v1/items?pageSize=200&venueId=3d532a3d-dec4-4b44-b796-2c7dfbaa9c5f"
        guard let url = URL(string: urlString),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let payload = try? JSONDecoder().decode(ProgrammePayload.self, from: data)
        else { return }
        let fresh = payload.data.rows.flatMap { $0.asEvents() }
        if !fresh.isEmpty {
            events = fresh.sorted { ($0.date, $0.start) < ($1.date, $1.start) }
        }
    }
}

private struct ProgrammePayload: Decodable {
    struct DataBox: Decodable { let rows: [Row] }
    struct Row: Decodable {
        struct Category: Decodable { let name: String }
        struct Metadata: Decodable {
            let artists: [String]?
            let organizationName: String?
        }
        struct Slot: Decodable {
            let startTime: String
            let endTime: String
            let validFrom: String?
            let validTo: String?
        }
        struct Session: Decodable {
            struct PlaceRef: Decodable { let name: String? }
            let id: String
            let sessionDate: String
            let startTime: String
            let endTime: String
            let place: PlaceRef?
        }
        let id: String
        let name: String
        let category: Category?
        let metadata: Metadata?
        let organiserName: String?
        let timeSlots: [Slot]?
        let sessions: [Session]?

        func asEvents() -> [BiennaleEvent] {
            let cat = category?.name ?? ""
            guard cat == "Performance" || cat == "Conversation" else { return [] }
            let artist = (metadata?.artists ?? []).filter { !$0.isEmpty }.joined(separator: ", ")
            var result: [BiennaleEvent] = []
            if let sessions, !sessions.isEmpty {
                for s in sessions {
                    result.append(BiennaleEvent(
                        id: s.id, title: name, category: cat, date: s.sessionDate,
                        start: String(s.startTime.prefix(5)), end: String(s.endTime.prefix(5)),
                        artist: artist.isEmpty ? nil : artist,
                        organisation: metadata?.organizationName ?? organiserName,
                        placeName: s.place?.name,
                        officialURL: "https://indiabiennale.culture.gov.in/calendar-of-events"))
                }
                return result
            }
            for slot in timeSlots ?? [] {
                guard let from = slot.validFrom else { continue }
                // Single-day slots have validTo null; ranges run daily.
                var day = from
                var guardCount = 0
                while guardCount < 31 {
                    result.append(BiennaleEvent(
                        id: "\(id)-\(day)", title: name, category: cat, date: day,
                        start: String(slot.startTime.prefix(5)), end: String(slot.endTime.prefix(5)),
                        artist: artist.isEmpty ? nil : artist,
                        organisation: metadata?.organizationName ?? organiserName,
                        officialURL: "https://indiabiennale.culture.gov.in/calendar-of-events"))
                    guard let to = slot.validTo, day < to,
                          let next = Self.nextDay(day) else { break }
                    day = next
                    guardCount += 1
                }
            }
            return result
        }

        static func nextDay(_ day: String) -> String? {
            let f = DateFormatter()
            f.calendar = Calendar(identifier: .gregorian)
            f.timeZone = TimeZone(identifier: "Asia/Kolkata")
            f.dateFormat = "yyyy-MM-dd"
            guard let d = f.date(from: day),
                  let next = Calendar(identifier: .gregorian).date(byAdding: .day, value: 1, to: d)
            else { return nil }
            return f.string(from: next)
        }
    }
    let data: DataBox
}
