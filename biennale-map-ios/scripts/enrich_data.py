#!/usr/bin/env python3
"""Enrich places.json + build events.json from the Biennale public API.

Sources (public, fetched 25 Dec 2026):
- Map POIs: GET /booking-api/api/v1/venues/purana-qila/map (39 places)
- Programme: GET /booking-api/api/v1/items?pageSize=200&venueId=<PQ uuid>
  (92 items: exhibitions, performances, conversations, with HTML
  descriptions, metadata artists/curators/organisation, timeSlots, sessions)
- Images: item id -> imageUrl embedded in the site home/calendar HTML
  (booking-media URLs; primaryMediaId alone does not resolve).

Place-to-item mapping below is manual and conservative: only clear matches.
Unmatched places keep their map description and show no invented detail.
"""
import html
import json
import re
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "BiennaleMap"
BASE = "https://indiabiennale.culture.gov.in"
PQ = "3d532a3d-dec4-4b44-b796-2c7dfbaa9c5f"

# place id -> programme item name(s), clear matches only
PLACE_ITEMS = {
    "audi": ["The Panchtattva Museum", "The Memory Of Matter; An Exhibition Within Panchatattva (Seetu Kohli Home)"],
    "event-sher-mandal": ["The Infinite Circle"],
    "rmz": ["Three Measures Of The World"],
    "pav": ["Jhulā"],
    "event-behind-tricolour": ["अक्स (AKS) Stone Remembers The River"],
    "serendipity": ["Maskulture प्रतितबिंब - TÜKÖRKÉP Reflections Of Identity, Tradition And Transformation"],
    "dag": ["Through Me Runs The Ancient Water"],
    "amenities": ["Turning Point"],
    "pav-payal-seema": ["A Living Light : Contemporary Indian Craftsmanship"],
    "student-entry": ["36 Positions By Navid Tschopp"],
    "student-ardee": ["Between Stone And Water"],
    "pati": ["Sacred Waters: Chhath Puja And Pind Daan", "Swarnim",
             "Dialogues Across Time: The Golden Rising A Golden Voyage Across Time Illuminating The Oneness Of All Existence"],
    "skh-vip": ["Charpai Sarai", "Hakchang—Polang"],
    "asi-museum": ["Anant: A Rare 18th Century Mahabharata Scroll"],
    "excavation": ["Tat Tvam Asi – The Mirror Within"],
    "jsw": ["Panchmahabhuta"],
    "storage": ["Sculpture Exhibition"],
    "student-entry-gate": ["Her Well Speaks / उणी बावड़ी बोलै"],
    "knma-moc": ["The Student Biennale"],
    "knma": ["Sui Dhaga – The Continuing Threadline"],
    "knma-premjish": ["When These Walls Talk & The Palace Of Neon Light"],
    "sui-dhaga-ahad-anhad": ["Unsettled Matter/s"],
    "odissa": ["Wheels — Art Exchange & Residency"],
    "british-council": ["Chatudhara Bhagavad Gita A Living Text"],
    "arushi-arts-kingdom-netherlands": ["The Chairs Between Us — A Shared Sky Pavilion"],
    "uae-stir": ["Rannjogini"],
    "amar-rajesh-photography": ["Kingdom Of Earth"],
    "repatriation-iih-x-asi": ["Godrej Pavilion"],
    "the-mirror-within-naresh-kumavat": ["ADFF : STIR Delhi"],
    "godrej-pavilion-pq": ["Godrej Pavilion"],
}


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "BiennaleMap data refresh"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8", "ignore")


def strip_html(s):
    if not s:
        return ""
    s = re.sub(r"<(script|style)[^>]*>.*?</\1>", " ", s, flags=re.S | re.I)
    s = re.sub(r"</(p|h\d|li|div|br)>", "\n", s, flags=re.I)
    s = re.sub(r"<[^>]+>", " ", s)
    s = html.unescape(s)
    s = re.sub(r"[ \t]+", " ", s)
    s = re.sub(r"\n\s*\n+", "\n\n", s)
    return s.strip()


def short(s, limit=1400):
    s = s.strip()
    if len(s) <= limit:
        return s
    cut = s[:limit].rsplit(". ", 1)[0]
    return (cut + ".") if len(cut) > 200 else s[:limit].rstrip() + "…"


def people(item):
    md = item.get("metadata") or {}
    artists = [a for a in (md.get("artists") or []) if a]
    curators = [c for c in (md.get("curators") or []) if c]
    org = md.get("organizationName") or md.get("organization") or item.get("organiserName")
    return artists, curators, org


def timing(item):
    ts = item.get("timeSlotSummary")
    if not ts:
        return None, None
    times = f"{ts['firstStart']}–{ts['lastEnd']}" if ts.get("firstStart") else None
    dates = None
    if ts.get("validFrom"):
        dates = ts["validFrom"] + (f" to {ts['validTo']}" if ts.get("validTo") else "")
    return times, dates


def main():
    items = json.loads(fetch(f"{BASE}/booking-api/api/v1/items?pageSize=200&venueId={PQ}"))["data"]["rows"]
    by_name = {}
    for it in items:
        by_name.setdefault(it["name"], it)

    # item id -> image URL from embedded site HTML
    images = {}
    for page in ["/", "/calendar-of-events"]:
        try:
            h = fetch(BASE + page).replace('\\"', '"')
        except Exception:
            continue
        for m in re.finditer(
            r'"id":"([0-9a-f-]{36})","name":"[^"]+","venueName":"PURANA QILA".{0,800}?"imageUrl":"([^"]+)"',
            h, re.S,
        ):
            images[m.group(1)] = m.group(2)

    data = json.loads((APP / "places.json").read_text())
    enriched = 0
    for place in data["places"]:
        names = PLACE_ITEMS.get(place["id"], [])
        matched = [by_name[n] for n in names if n in by_name]
        if not matched:
            for k in ("detail", "artist", "organisation", "timings", "dates", "imageURL", "officialURL"):
                place.pop(k, None)
            continue
        enriched += 1
        first = matched[0]
        desc = "\n\n".join(
            (f"{m['name']}\n" if len(matched) > 1 else "") + short(strip_html(m.get("description")), 900)
            for m in matched if strip_html(m.get("description"))
        )
        artists, curators, org = [], [], None
        for m in matched:
            a, c, o = people(m)
            artists += [x for x in a if x not in artists]
            curators += [x for x in c if x not in curators]
            org = org or o
        times, dates = timing(first)
        place["detail"] = short(desc, 1800)
        place["artist"] = ", ".join(artists + ([f"Curated by {', '.join(curators)}"] if curators else [])) or None
        place["organisation"] = org
        place["timings"] = times
        place["dates"] = dates
        place["imageURL"] = images.get(first["id"])
        place["officialURL"] = f"{BASE}/venues/purana-qila/map?to={place['id']}"
        place = {k: v for k, v in place.items() if v not in (None, "")}
        data["places"][data["places"].index(next(p for p in data["places"] if p["id"] == place["id"]))] = place
    (APP / "places.json").write_text(json.dumps(data, ensure_ascii=False, indent=1))
    print(f"places enriched {enriched}/39, images {len(images)}")

    # Events: performances + conversations. timeSlots with validTo null are
    # single-day on validFrom; explicit sessions carry their own date/place.
    place_by_item = {}
    for pid, names in PLACE_ITEMS.items():
        for n in names:
            place_by_item[n] = pid
    events = []
    for it in items:
        cat = (it.get("category") or {}).get("name", "")
        if cat not in ("Performance", "Conversation"):
            continue
        artists, curators, org = people(it)
        base = {
            "title": it["name"],
            "category": cat,
            "description": short(strip_html(it.get("description")), 900),
            "artist": ", ".join(artists) or None,
            "organisation": org,
            "imageURL": images.get(it["id"]),
            "placeID": place_by_item.get(it["name"]),
            "officialURL": f"{BASE}/calendar-of-events",
        }
        sessions = it.get("sessions") or []
        if sessions:
            for s in sessions:
                events.append({**base, "id": s["id"], "date": s["sessionDate"],
                               "start": s["startTime"][:5], "end": s["endTime"][:5],
                               "placeName": (s.get("place") or {}).get("name")})
        else:
            for slot in it.get("timeSlots") or []:
                start_date = slot.get("validFrom")
                if not start_date:
                    continue
                # Range slots for performances run daily in that window;
                # expand at most 31 days so the file stays small.
                from datetime import date, timedelta
                d0 = date.fromisoformat(start_date)
                d1 = date.fromisoformat(slot["validTo"]) if slot.get("validTo") else d0
                d = d0
                while d <= min(d1, d0 + timedelta(days=30)):
                    events.append({**base, "id": f"{it['id']}-{d.isoformat()}",
                                   "date": d.isoformat(),
                                   "start": slot["startTime"][:5], "end": slot["endTime"][:5],
                                   "placeName": None})
                    d += timedelta(days=1)
    events = [{k: v for k, v in e.items() if v not in (None, "")} for e in events]
    events.sort(key=lambda e: (e["date"], e["start"]))
    (APP / "events.json").write_text(json.dumps(
        {"source": f"{BASE}/booking-api/api/v1/items (Purana Qila programme)",
         "events": events}, ensure_ascii=False, indent=1))
    today = [e for e in events if e["date"] == "2026-12-25"]
    print(f"events {len(events)}, today 2026-12-25: {[(e['start'], e['title']) for e in today]}")


if __name__ == "__main__":
    main()
