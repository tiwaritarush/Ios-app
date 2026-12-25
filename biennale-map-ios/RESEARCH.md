# India Biennale Purana Qila map: research and extracted data

Extracted 25 Dec 2026 (IST) from the public site and its public API. No coordinates were invented or geocoded by hand: every lat/lng below is copied verbatim from the API response.

## Source and endpoint (the actual data feed)

- Page: https://indiabiennale.culture.gov.in/venues/purana-qila/map
- Map data API (found in the page JS bundle, chunk `44ie2-hzypga_.js`, which does `fetch(${base}/venues/${venueId}/map)` with base = booking API):
  `GET https://indiabiennale.culture.gov.in/booking-api/api/v1/venues/purana-qila/map`
  Response shape: `{success, data: {map: {venue, config, pois, walkways}}}`. The venue UUID also works in place of the slug; the venue code `PQ` returns 404.
- Venue list API: `GET https://indiabiennale.culture.gov.in/booking-api/api/v1/venues` (20 venues, see below).
- CMS API base also present in the bundles (`https://indiabiennale.culture.gov.in/cms-api/api/v1`) but the venue map is served by the booking API, not CMS. `/cms-api/api/v1/venues` is 404.
- Other public bases in the HTML: booking site `https://indiabiennale.culture.gov.in/booking-ticket/`.

## Map technology (from the JS bundles)

- Next.js (Turbopack) front end; the map page is client-rendered ("Loading map..." in the server HTML), data fetched client-side with `cache: "no-store"`.
- Leaflet (dynamically imported), markers are Leaflet `divIcon`s (26x26, coloured circle with an emoji/symbol), popups built as HTML strings.
- Tile layers combined in one layer group:
  - Bhuvan (NRSC/ISRO) WMS: `https://bhuvan-vec1.nrsc.gov.in/bhuvan/gwc/service/wms`, layer `india3`, PNG, maxNativeZoom 16, suppressed at zoom >= 10 inside a Delhi bounding box [[28.2, 76.75], [28.95, 77.65]] so OSM shows there.
  - OpenStreetMap raster: `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, maxNativeZoom 19, minZoom 10 within that Delhi box.
  - Map options: maxZoom 21, scroll wheel zoom on, maxBounds [[5, 66], [38.5, 99]] (India), minZoom 4.
- Config for Purana Qila: centerLat 28.6096, centerLng 77.2437, defaultZoom 17, bounds null (so setView, not fitBounds).
- Category colours in the bundle: Embassy #1d4ed8, Partner #a16207, Event #dc2626, Pavilion #7c3aed, Gallery #9333ea, Hospitality #ea580c, Amenities #0f766e, Entry #0284c7, Museum #b45309, Site #475569, Monument #a16207, fallback #64748b. Note: one POI category, Institution, has no colour entry, so it renders in the fallback grey.
- Features in code, matching the browser inspection: search box ("Search pavilion, gallery, gate...") filtering name/category/description; Start and Destination dropdowns (Start also offers "Current location"); marker popup with name, category, description, "Verified public coordinate" or "Unverified location", source string, and a "Navigate Here" button; deep link `?to=<poi-id>` preselects a destination.
- Routing: the API returns 50 walkway polylines (533 path points total) for Purana Qila. The client builds a graph from them and routes start to destination along walkways, drawing a polyline and a walking-distance badge. Live location uses `navigator.geolocation.watchPosition`, shown only when inside the venue boundary check; there is no standalone locate button, it is driven by choosing "Current location" as Start.
- External navigation: if the user or destination is outside the venue boundary, "Navigate Here" opens Google Maps directions (`https://www.google.com/maps/dir/?api=1&destination=<lat>,<lng>`, with the user's origin added when they are within 1500 km by the code's haversine check); inside, it stays on the internal map.

## Purana Qila centre, verified

- Official API centre and venue coordinate: 28.6096, 77.2437 (config.centerLat/centerLng and the venues list latitude/longitude agree).
- Cross-check: Wikipedia lists Purana Qila at 28.60944, 77.24417 (https://en.wikipedia.org/wiki/Purana_Qila), about 50 m east of the API centre. The API centre sits inside the fort and inside the POI spread (lat 28.606773 to 28.612128, lng 77.240492 to 77.246017), so use the API centre for fidelity to the site; the Wikipedia point is the monument reference point.
- Venue address from the API: Mathura Road, Near Delhi Zoo, New Delhi, Delhi 110003. Hours 07:00 to 21:00. Venue id `3d532a3d-dec4-4b44-b796-2c7dfbaa9c5f`, code PQ, siteMapSlug `purana-qila`.

## Markers: 39 POIs

All 39 are `verified: true` in the API. Categories: Gallery 8, Site 7, Pavilion 6, Event 5, Partner 3, Entry 3, Embassy 2, Hospitality 2, Amenities 1, Museum 1, Institution 1.

Data quality notes, faithful to the source:

- IDs are legacy slugs that often do not match the current names (for example id `swiss-embassy` is now "Bara Darwaza", id `audi` is the Panchtattva Pavilion, id `nmacc` is "UAE"). They are kept verbatim in places.json because the site deep link `?to=<id>` uses them. Do not rename them if you want parity with the site.
- Descriptions are mostly just the name repeated, some containing a literal backslash-n line break in the API string. In places.json those literal `\n` sequences are normalised to a space; nothing else was changed. Only one description adds information: The Infinite Circle, "Event at Sher Mandal."
- Godrej Pavilion has `description: null` in the API, so places.json carries an empty string for it.
- Source strings: "Provided site coordinate" x29, "Provided coordinates" x7, one latitude-corrected, one longitude-corrected, and Chaturdhara is "Same location as Swiss Embassy, as provided" (its coordinates are near, not identical to, Bara Darwaza).
- Spelling is as served, including "Raepatriated", "METAPRISIM", "Bhagvad Gita", "Swaranim" (in the Bihar Museum entry) and "Panchamahabhuta".

| # | id | name | category | lat | lng | symbol | source | description |
|---|---|---|---|---|---|---|---|---|
| 1 | `swiss-embassy` | Bara Darwaza | Embassy | 28.608819 | 77.242203 | 🏛 | Provided site coordinate | Bara Darwaza |
| 2 | `audi` | Panchtattva Pavilion by Seetu Kohli Home | Partner | 28.608885 | 77.24302 | ◆ | Provided site coordinate | Panchtattva Pavilion by Seetu Kohli Home |
| 3 | `event-sher-mandal` | The Infinite Circle | Event | 28.608081 | 77.243049 | 🎪 | Provided site coordinate | Event at Sher Mandal. |
| 4 | `rmz` | Three Measures of the World | Partner | 28.60794 | 77.243191 | ◆ | Provided site coordinate | Three Measures of the World |
| 5 | `pav` | Jhulā: St+art Foundation | Pavilion | 28.607344 | 77.244192 | 🏕 | Provided site coordinate | Jhulā: St+art Foundation |
| 6 | `north-east` | Echoes of the Soil: Return of the Heritage, 2026 | Site | 28.607182 | 77.243891 | 📍 | Provided site coordinate | Echoes of the Soil: Return of the Heritage, 2026 |
| 7 | `event-behind-tricolour` | (AKS) A series of art installations by Vibhor Sogani | Event | 28.606773 | 77.244743 | 🎪 | Provided site coordinate | (AKS) A series of art installations by Vibhor Sogani |
| 8 | `serendipity` | BuSHOW - The Many Faces of Hungary | Event | 28.607023 | 77.245135 | 🎪 | Provided site coordinate | BuSHOW - The Many Faces of Hungary |
| 9 | `dag` | Through Me Runs the Ancient Water | Gallery | 28.607175 | 77.245399 | 🖼 | Provided site coordinate | Through Me Runs the Ancient Water |
| 10 | `hospitality` | METAPRISIM | Hospitality | 28.60731 | 77.245554 | 🍽 | Provided site coordinate | METAPRISIM |
| 11 | `amenities` | Turning Point | Amenities | 28.607258 | 77.245761 | 🚻 | Provided site coordinate | Turning Point |
| 12 | `pav-payal-seema` | A Living Light: Contemporary Indian Craftsmanship | Pavilion | 28.608298 | 77.24401 | 🏕 | Provided site coordinate | A Living Light: Contemporary Indian Craftsmanship |
| 13 | `dhoomil` | Gallery of Raepatriated and Confiscated Antiquities-ASI and IIH | Gallery | 28.609084 | 77.243438 | 🖼 | Provided site coordinate | Gallery of Raepatriated and Confiscated Antiquities-ASI and IIH |
| 14 | `student-entry` | 36 Positions by Navid Tschopp | Entry | 28.609276 | 77.244063 | 🚶 | Provided site coordinate | 36 Positions by Navid Tschopp |
| 15 | `student-ardee` | Between Stone and Soil | Entry | 28.609288 | 77.246017 | 🚶 | Provided site coordinate | Between Stone and Soil |
| 16 | `pati` | Bihar Museum: The Sacred Water: Chhath Puja and Pind Daan, Abheraj Baldota Foundation: Swaranim, Indian Museum: Dialogues Across Time: The Golden Rising (A Prelude) | Site | 28.609318 | 77.24544 | 📍 | Provided site coordinate (latitude corrected) | Bihar Museum: The Sacred Water: Chhath Puja and Pind Daan, Abheraj Baldota Foundation: Swaranim, Indian Museum: Dialogues Across Time: The Golden Rising (A Prelude) |
| 17 | `skh-vip` | The Charpai Project and Hakchang—Polang | Site | 28.609595 | 77.244374 | ★ | Provided site coordinate | The Charpai Project and Hakchang—Polang |
| 18 | `asi-museum` | Anant: A Rare 18th Century Mahabharata Scroll | Museum | 28.610758 | 77.24439 | 🏺 | Provided site coordinate | Anant: A Rare 18th Century Mahabharata Scroll |
| 19 | `excavation` | The Mirror Men | Site | 28.611215 | 77.243458 | 📍 | Provided site coordinate | The Mirror Men |
| 20 | `jsw` | Panchamahabhuta | Partner | 28.611378 | 77.243315 | ◆ | Provided site coordinate | Panchamahabhuta |
| 21 | `hospitality-jsw` | J J SCHOOL OF ART | Hospitality | 28.611797 | 77.242899 | 🍽 | Provided site coordinate | J J SCHOOL OF ART |
| 22 | `hungary` | ODISHA STATE | Embassy | 28.612128 | 77.242443 | 🏛 | Provided site coordinate (longitude corrected) | ODISHA STATE |
| 23 | `storage` | Sculptures from Satish Gujral | Site | 28.612075 | 77.242169 | 📦 | Provided site coordinate | Sculptures from Satish Gujral |
| 24 | `nmacc` | UAE | Gallery | 28.611931 | 77.241933 | 🖼 | Provided site coordinate | UAE |
| 25 | `pav-states` | AMAR RAMESH PHOTOGRAPHY | Pavilion | 28.611865 | 77.241874 | 🏕 | Provided site coordinate | AMAR RAMESH PHOTOGRAPHY |
| 26 | `student-entry-gate` | Her Well Speaks by Chila Kumari Burman | Entry | 28.61186 | 77.241708 | 🚶 | Provided site coordinate | Her Well Speaks by Chila Kumari Burman |
| 27 | `knma-moc` | STUDENTS BIENNALE (ARDEE FOUNDATION) | Gallery | 28.612049 | 77.24093 | 🖼 | Provided site coordinate | STUDENTS BIENNALE (ARDEE FOUNDATION) |
| 28 | `knma` | The Continuing Threadline—Keynote Exhibition of Sui Dhaga 2026 | Gallery | 28.611084 | 77.241578 | 🖼 | Provided site coordinate | The Continuing Threadline—Keynote Exhibition of Sui Dhaga 2026 |
| 29 | `knma-premjish` | When These Walls Talk | Gallery | 28.61098 | 77.241528 | 🏛️ | Provided coordinates | When These Walls Talk |
| 30 | `sui-dhaga-ahad-anhad` | Unsettled Matter/s by Roobina Karode and Premjish Achari | Event | 28.610295 | 77.241558 | 🎪 | Provided coordinates | Unsettled Matter/s by Roobina Karode and Premjish Achari |
| 31 | `odissa` | Wheels | Site | 28.611334 | 77.242206 | 📍 | Provided coordinates | Wheels |
| 32 | `british-council` | Chaturdhara: Bhagvad Gita, A Living Text | Institution | 28.611288 | 77.242239 | 🏛️ | Same location as Swiss Embassy, as provided | Chaturdhara: Bhagvad Gita, A Living Text |
| 33 | `three-measures` | GALLERIE NVYA | Event | 28.611248 | 77.242265 | 🎪 | Provided coordinates | GALLERIE NVYA |
| 34 | `arushi-arts-kingdom-netherlands` | A Shared Sky Pavilion holds 'The Chairs Between Us' | Gallery | 28.611117 | 77.241955 | 🎨 | Provided coordinates | A Shared Sky Pavilion holds 'The Chairs Between Us' |
| 35 | `uae-stir` | Rannjogini | Site | 28.610997 | 77.242668 | 📍 | Provided coordinates | Rannjogini |
| 36 | `amar-rajesh-photography` | Kingdom of Earth | Gallery | 28.61029 | 77.242244 | 📷 | Provided coordinates | Kingdom of Earth |
| 37 | `repatriation-iih-x-asi` | Shadows of the Arches | Pavilion | 28.610084 | 77.242544 | 🎪 | Provided site coordinate | Shadows of the Arches |
| 38 | `the-mirror-within-naresh-kumavat` | STIR (MOAT) | Pavilion | 28.608848 | 77.240492 | 🎪 | Provided site coordinate | STIR (MOAT) |
| 39 | `godrej-pavilion-pq` | Godrej Pavilion | Pavilion | 28.6108225 | 77.2417731 | 🎪 | Provided site coordinate | (null in API) |

## Output file

`BiennaleMap/places.json` in the requested schema: venue, center, and places with id, name, category, lat, lng, description. Symbol, verified and source are in the table above but deliberately not in the JSON, to match the schema exactly. Add them back from the API if the iOS app wants marker glyphs.

## Other venues (from the venues API, all ACTIVE)

| code | name | lat | lng | siteMapSlug | hasSiteMap |
|---|---|---|---|---|---|
| PQ | Purana Qila | 28.6096 | 77.2437 | purana-qila | yes |
| RF | Red Fort | 28.6555 | 77.241 | red-fort | yes |
| MQM | Qutub Minar | 28.5245 | 77.1855 | qutub-minar | no |
| HTSS | Humayun's Tomb | 28.593951 | 77.244225 | humayun-s-tomb | no |
| IGNCA | Indira Gandhi National Centre for the Arts | 28.6265 | 77.219 | indira-gandhi-national-centre-for-the-arts | no |
| LK | Lalit Kala Akademi | 28.6267 | 77.2325 | lalit-kala-akademi | no |
| LG | Lodhi Garden | 28.593 | 77.22 | lodhi-garden | yes |
| MEHRAULI | Mehrauli | 28.5195 | 77.181 | mehrauli | no |
| QRP | Qila Rai Pithora | 28.528212 | 77.202037 | qila-rai-pithora | no |
| NSD | National School of Drama | 28.62505 | 77.23409 | national-school-of-drama | no |
| SD | Safdarjung Tomb | 28.5893 | 77.2106 | safdarjung-tomb | yes |
| SB | Sabz Burj | 28.59317 | 77.24366 | sabz-burj | no |
| SNA | Sangeet Natak Akademi | 28.62427 | 77.23035 | sangeet-natak-akademi | no |
| IHC | India Habitat Centre | 28.58974 | 77.22501 | india-habitat-centre | no |
| SG | Sakri Gumti | 28.553432 | 77.201325 | sakri-gumti | yes |
| CG | Chhoti Gumti | 28.553284 | 77.20188 | chhoti-gumti | yes |
| JM | Jantar Mantar | 28.6253 | 77.2166 | jantar-mantar | no |
| BARAKHAMBATOMB | Barah Khamba | 28.552841 | 77.20229 | barah-khamba | yes |
| HKH | Hauz khas | 28.55329 | 77.19332 | hauz-khas | no |
| SNN | Sundar Nursery | 28.595807 | 77.245254 | sundar-nursery | no |

Site-map POI counts checked via the same map endpoint for the other hasSiteMap venues: Red Fort 66 POIs, Lodhi Garden 3, Safdarjung Tomb 3, Sakri Gumti 1, Chhoti Gumti 1, Barah Khamba 1. Only Purana Qila returned walkways (50); the others returned an empty walkways array. Map pages follow the same pattern, for example https://indiabiennale.culture.gov.in/venues/red-fort/map.

## Confidence and gaps

- High confidence: the 39 names match the browser-inspected dropdown list one for one, in the same order, and coordinates, categories, centre and zoom come straight from the site's own API. This is the exact dataset the Leaflet map renders.
- The API is public and unauthenticated as fetched; it may change as organisers update POIs (venue record updatedAt 2026-12-24). Re-fetch before shipping rather than treating places.json as permanent.
- Gaps: no photos, opening hours per POI, or richer descriptions in the map payload; descriptions are name repeats. Walkway geometry was counted but not exported into places.json (schema has no field for it); fetch it from the endpoint above if in-app walking routes are wanted. Boundary polygon: config.bounds is null, and the client boundary check uses the map object, so there is no explicit venue polygon in this payload.
- Tile licensing for an iOS port: OSM tiles and Bhuvan WMS have their own usage terms; Apple MapKit would avoid both, at the cost of a different basemap look.
