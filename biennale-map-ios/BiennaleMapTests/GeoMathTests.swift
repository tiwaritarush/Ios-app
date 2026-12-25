import CoreLocation
import XCTest
@testable import BiennaleMap

final class GeoMathTests: XCTestCase {
    // Purana Qila centre, the venue the app opens on.
    private let venue = CLLocationCoordinate2D(latitude: 28.6096, longitude: 77.2437)

    func testDistanceToSelfIsZero() {
        XCTAssertEqual(GeoMath.distanceMeters(from: venue, to: venue), 0, accuracy: 0.001)
    }

    func testDistanceOneDegreeOfLatitude() {
        // One degree of latitude is about 111 km anywhere on Earth.
        let north = CLLocationCoordinate2D(latitude: venue.latitude + 1, longitude: venue.longitude)
        let distance = GeoMath.distanceMeters(from: venue, to: north)
        XCTAssertEqual(distance, 111_000, accuracy: 1_500)
    }

    func testDistanceIsSymmetric() {
        let other = CLLocationCoordinate2D(latitude: 28.6139, longitude: 77.2090)
        XCTAssertEqual(
            GeoMath.distanceMeters(from: venue, to: other),
            GeoMath.distanceMeters(from: other, to: venue),
            accuracy: 0.001
        )
    }

    func testBearingDueNorth() {
        let north = CLLocationCoordinate2D(latitude: venue.latitude + 0.01, longitude: venue.longitude)
        XCTAssertEqual(GeoMath.bearingDegrees(from: venue, to: north), 0, accuracy: 0.5)
    }

    func testBearingDueEast() {
        let east = CLLocationCoordinate2D(latitude: venue.latitude, longitude: venue.longitude + 0.01)
        XCTAssertEqual(GeoMath.bearingDegrees(from: venue, to: east), 90, accuracy: 0.5)
    }

    func testBearingDueSouthAndWest() {
        let south = CLLocationCoordinate2D(latitude: venue.latitude - 0.01, longitude: venue.longitude)
        let west = CLLocationCoordinate2D(latitude: venue.latitude, longitude: venue.longitude - 0.01)
        XCTAssertEqual(GeoMath.bearingDegrees(from: venue, to: south), 180, accuracy: 0.5)
        XCTAssertEqual(GeoMath.bearingDegrees(from: venue, to: west), 270, accuracy: 0.5)
    }

    func testBearingAlwaysNormalised() {
        let targets = [
            CLLocationCoordinate2D(latitude: 28.70, longitude: 77.10),
            CLLocationCoordinate2D(latitude: 28.50, longitude: 77.40),
            CLLocationCoordinate2D(latitude: 28.50, longitude: 77.10),
            CLLocationCoordinate2D(latitude: 28.70, longitude: 77.40)
        ]
        for target in targets {
            let bearing = GeoMath.bearingDegrees(from: venue, to: target)
            XCTAssertGreaterThanOrEqual(bearing, 0)
            XCTAssertLessThan(bearing, 360)
        }
    }

    func testCardinalDirections() {
        XCTAssertEqual(GeoMath.cardinalDirection(forBearing: 0), "N")
        XCTAssertEqual(GeoMath.cardinalDirection(forBearing: 45), "NE")
        XCTAssertEqual(GeoMath.cardinalDirection(forBearing: 90), "E")
        XCTAssertEqual(GeoMath.cardinalDirection(forBearing: 180), "S")
        XCTAssertEqual(GeoMath.cardinalDirection(forBearing: 270), "W")
        XCTAssertEqual(GeoMath.cardinalDirection(forBearing: 359), "N")
    }

    func testWalkingMinutes() {
        XCTAssertEqual(GeoMath.walkingMinutes(distanceMeters: 0), 1)
        XCTAssertEqual(GeoMath.walkingMinutes(distanceMeters: 80), 1)
        XCTAssertEqual(GeoMath.walkingMinutes(distanceMeters: 81), 2)
        XCTAssertEqual(GeoMath.walkingMinutes(distanceMeters: 800), 10)
    }

    func testFormattedDistance() {
        XCTAssertEqual(GeoMath.formattedDistance(meters: 240), "240 m")
        XCTAssertEqual(GeoMath.formattedDistance(meters: 999), "999 m")
        XCTAssertEqual(GeoMath.formattedDistance(meters: 1_200), "1.2 km")
    }

    func testPlaceDecodingWithNumericID() throws {
        let json = """
        { "venue": "Purana Qila",
          "center": { "lat": 28.6096, "lng": 77.2437 },
          "places": [ { "id": 7, "name": "Gate", "category": "Entrance",
                        "lat": 28.61, "lng": 77.24, "description": "Main gate" } ] }
        """
        let decoded = try JSONDecoder().decode(VenueData.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.venueName, "Purana Qila")
        XCTAssertEqual(decoded.places.first?.id, "7")
        XCTAssertEqual(decoded.places.first?.name, "Gate")
    }

    // MARK: - Category filter counts against bundled places.json

    func testEveryCategoryChipShowsItsPlaces() {
        let store = PlaceStore()
        XCTAssertEqual(store.places.count, 39)
        let expected = ["Gallery": 8, "Site": 7, "Pavilion": 6, "Event": 5,
                        "Partner": 3, "Entry": 3, "Embassy": 2, "Hospitality": 2,
                        "Amenities": 1, "Museum": 1, "Institution": 1]
        for (category, count) in expected {
            let filtered = PlaceFilter.places(store.places, category: category, query: "")
            XCTAssertEqual(filtered.count, count, "category \(category)")
            XCTAssertTrue(filtered.allSatisfy { $0.category == category })
        }
        // Case and whitespace in the chip label must not empty the map.
        XCTAssertEqual(PlaceFilter.places(store.places, category: " partner ", query: "").count, 3)
        XCTAssertEqual(PlaceFilter.places(store.places, category: "EMBASSY", query: "").count, 2)
        XCTAssertEqual(PlaceFilter.places(store.places, category: nil, query: "").count, 39)
    }

    func testAmenitySubfilters() {
        let store = PlaceStore()
        XCTAssertEqual(PlaceFilter.amenities(store.amenities, type: "washroom").count, 11)
        XCTAssertGreaterThan(PlaceFilter.amenities(store.amenities, type: "food").count, 0)
        XCTAssertGreaterThan(PlaceFilter.amenities(store.amenities, type: "parking").count, 0)
        // No drinking water in OSM nearby: honestly empty, never invented.
        XCTAssertEqual(PlaceFilter.amenities(store.amenities, type: "water").count, 0)
    }

    func testEnrichedDetailsPresent() {
        let store = PlaceStore()
        XCTAssertGreaterThanOrEqual(store.places.filter { $0.detail != nil }.count, 30)
        XCTAssertGreaterThanOrEqual(store.places.filter { $0.imageURL != nil }.count, 30)
    }

    // MARK: - Events grouping and live logic

    func testEventLiveAndSoon() {
        let event = BiennaleEvent(id: "t", title: "Flute", category: "Performance",
                                  date: "2026-12-25", start: "16:00", end: "19:00")
        let during = BiennaleEvent.dateTime(date: "2026-12-25", time: "17:00")!
        let before = BiennaleEvent.dateTime(date: "2026-12-25", time: "15:30")!
        let after = BiennaleEvent.dateTime(date: "2026-12-25", time: "19:30")!
        XCTAssertTrue(event.isLive(now: during))
        XCTAssertFalse(event.isLive(now: before))
        XCTAssertFalse(event.isLive(now: after))
        XCTAssertTrue(event.startsSoon(now: before))
    }

    func testBundledEventsIncludeTodayCultural() {
        let store = PlaceStore()
        let today = store.events.filter { $0.date == "2026-12-25" && $0.category == "Performance" }
        let titles = Set(today.map(\.title))
        XCTAssertTrue(titles.contains("Music – Creative And Experimental (Flute)"))
        XCTAssertTrue(titles.contains("Music - Sugam Sangeet"))
        XCTAssertTrue(titles.contains("Dance - Bharatnatyam"))
    }
}
