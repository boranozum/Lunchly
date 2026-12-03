// Restaurant search near a group's office, for adding places to the group's
// list (F-42, design board 44). Keeps the Google key on the server.
//
// POST { "action": "search", "groupId": "...", "query": "köfte", "lang": "tr" }
// POST { "action": "nearby", "groupId": "...", "lang": "tr" }   // popular places close by
//   → { "results": [{ googlePlaceId, name, cuisine, address, rating,
//                     priceLevel, lat, lng, distanceMeters, walkMinutes,
//                     driveMinutes, travelMode }] }
// POST { "action": "travel", "groupId": "...", "placeIds": [1, 2],
//        "keepWalk": false }
//   → { "places": [{ id, walkMinutes, driveMinutes }] }
//
// Only members of the group may call it (the group and place rows are read
// and written with the caller's token, so RLS decides).
//
// Search results carry estimates from the straight-line distance (F-42
// allows this), so typing a search costs no routing calls: walking at
// 80 m per minute over distance × 1.3, driving at 25 km/h over distance × 1.4.
// "travel" replaces them on saved places with real times from the Routes API:
// walking, and driving with typical traffic at noon on the next workday. It
// fills in the places' walk_minutes (unless keepWalk) and drive_minutes. If
// Routes fails, nothing is written and it answers 502 travel_unavailable.
//
// Needs the secret GOOGLE_MAPS_API_KEY with Places API (New) and Routes API
// enabled (the same key the `geo` function uses).

import { createClient } from "npm:@supabase/supabase-js@2";
import { logUsage } from "../_shared/usage.ts";

const GOOGLE_KEY = Deno.env.get("GOOGLE_MAPS_API_KEY") ?? "";
const SEARCH_RESULTS = 8;
const NEARBY_RESULTS = 10;
const BIAS_RADIUS_M = 2000;
const MAX_TRAVEL_PLACES = 25;

const FIELDS = [
  "places.id",
  "places.displayName",
  "places.primaryTypeDisplayName",
  "places.shortFormattedAddress",
  "places.rating",
  "places.priceLevel",
  "places.location",
].join(",");

type LatLng = { lat: number; lng: number };

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function language(lang: unknown): string {
  return lang === "en" ? "en" : "tr";
}

/// Great-circle distance in metres.
function distance(a: LatLng, b: LatLng): number {
  const r = 6371000;
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * r * Math.asin(Math.sqrt(h));
}

const clampMinutes = (m: number) => Math.min(120, Math.max(1, Math.ceil(m)));

export function walkMinutes(meters: number): number {
  return clampMinutes((meters * 1.3) / 80);
}

/// 25 km/h through city streets, about what lunchtime Ankara allows.
export function driveMinutes(meters: number): number {
  return clampMinutes((meters * 1.4) / (25000 / 60));
}

/// Minutes east of UTC in [timeZone] at [at], e.g. 180 for Europe/Istanbul.
function utcOffsetMinutes(timeZone: string, at: Date): number {
  const name = new Intl.DateTimeFormat("en-US", { timeZone, timeZoneName: "longOffset" })
    .formatToParts(at)
    .find((p) => p.type === "timeZoneName")?.value ?? "GMT";
  const m = /GMT([+-])(\d{2}):?(\d{2})?/.exec(name);
  if (!m) return 0;
  return (m[1] === "-" ? -1 : 1) * (Number(m[2]) * 60 + Number(m[3] ?? 0));
}

/// 12:00 local time on the next Monday–Friday that is still ahead, as an
/// RFC 3339 timestamp: when the group actually drives.
export function nextLunchtime(timeZone: string, now = new Date()): string {
  let tz = timeZone;
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: tz });
  } catch {
    tz = "Europe/Istanbul";
  }
  const offset = utcOffsetMinutes(tz, now);
  const local = new Date(now.getTime() + offset * 60000);
  for (let day = 0; day < 8; day++) {
    const noon = Date.UTC(local.getUTCFullYear(), local.getUTCMonth(), local.getUTCDate() + day, 12);
    const weekday = new Date(noon).getUTCDay();
    const at = noon - offset * 60000;
    if (weekday !== 0 && weekday !== 6 && at > now.getTime() + 5 * 60000) {
      return new Date(at).toISOString();
    }
  }
  return new Date(now.getTime() + 86400000).toISOString();
}

const PRICE: Record<string, number> = {
  PRICE_LEVEL_FREE: 1,
  PRICE_LEVEL_INEXPENSIVE: 1,
  PRICE_LEVEL_MODERATE: 2,
  PRICE_LEVEL_EXPENSIVE: 3,
  PRICE_LEVEL_VERY_EXPENSIVE: 4,
};

// deno-lint-ignore no-explicit-any
function toResult(p: any, office: LatLng | null, walkLimit: number) {
  const loc = p.location
    ? { lat: p.location.latitude as number, lng: p.location.longitude as number }
    : null;
  const meters = loc && office ? Math.round(distance(office, loc)) : null;
  return {
    googlePlaceId: p.id as string,
    name: (p.displayName?.text as string) ?? "",
    cuisine: (p.primaryTypeDisplayName?.text as string) ?? null,
    address: (p.shortFormattedAddress as string) ?? null,
    rating: typeof p.rating === "number" ? p.rating : null,
    priceLevel: PRICE[p.priceLevel as string] ?? null,
    lat: loc?.lat ?? null,
    lng: loc?.lng ?? null,
    distanceMeters: meters,
    walkMinutes: meters == null ? null : walkMinutes(meters),
    driveMinutes: meters == null ? null : driveMinutes(meters),
    // The mode the place would get once saved (same rule as the database).
    travelMode: meters == null ? null : walkMinutes(meters) <= walkLimit ? "walk" : "drive",
  };
}

async function google(path: string, body: unknown, groupId: string) {
  const res = await fetch(`https://places.googleapis.com/v1/places:${path}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": GOOGLE_KEY,
      "X-Goog-FieldMask": FIELDS,
    },
    body: JSON.stringify(body),
  });
  await logUsage({ provider: "google_places", operation: path, ok: res.ok, groupId });
  if (!res.ok) throw new Error(`places ${path} ${res.status}: ${await res.text()}`);
  // deno-lint-ignore no-explicit-any
  return ((await res.json()).places ?? []) as any[];
}

/// Minutes from [office] to each of [to] by [mode] (Routes API route matrix);
/// null where there is no route. Throws when the API call fails.
async function routeMinutes(
  office: LatLng,
  to: LatLng[],
  mode: "WALK" | "DRIVE",
  timeZone: string,
  groupId: string,
): Promise<(number | null)[]> {
  const waypoint = (p: LatLng) => ({
    waypoint: { location: { latLng: { latitude: p.lat, longitude: p.lng } } },
  });
  const res = await fetch(
    "https://routes.googleapis.com/distanceMatrix/v2:computeRouteMatrix",
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": GOOGLE_KEY,
        "X-Goog-FieldMask": "originIndex,destinationIndex,duration,condition",
      },
      body: JSON.stringify({
        origins: [waypoint(office)],
        destinations: to.map(waypoint),
        travelMode: mode,
        ...(mode === "DRIVE"
          ? { routingPreference: "TRAFFIC_AWARE", departureTime: nextLunchtime(timeZone) }
          : {}),
      }),
    },
  );
  // Billed per element: one origin × the destinations.
  await logUsage({
    provider: "google_routes",
    operation: `matrix_${mode.toLowerCase()}`,
    units: to.length,
    ok: res.ok,
    groupId,
  });
  if (!res.ok) throw new Error(`routes ${mode} ${res.status}: ${await res.text()}`);
  const out: (number | null)[] = to.map(() => null);
  // deno-lint-ignore no-explicit-any
  for (const e of (await res.json()) as any[]) {
    // Index 0 is left out of the JSON (proto3 default).
    const i = (e.destinationIndex as number | undefined) ?? 0;
    const seconds = parseInt(String(e.duration ?? ""), 10);
    if (e.condition === "ROUTE_EXISTS" && Number.isFinite(seconds) && i < out.length) {
      out[i] = clampMinutes(seconds / 60);
    }
  }
  return out;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const auth = req.headers.get("Authorization") ?? "";
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: auth } } },
  );
  const { data: { user } } = await supabase.auth.getUser(auth.replace(/^Bearer /, ""));
  if (!user) return json({ error: "not_authenticated" }, 401);

  if (!GOOGLE_KEY) return json({ error: "places_unavailable" }, 503);

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid_request" }, 400);
  }
  const lang = language(body.lang);
  if (typeof body.groupId !== "string") return json({ error: "invalid_request" }, 400);

  // RLS: returns no row unless the caller is a member.
  const { data: group } = await supabase
    .from("groups")
    .select("office_lat, office_lng, timezone, max_walk_minutes")
    .eq("id", body.groupId)
    .maybeSingle();
  if (!group) return json({ error: "group_not_found" }, 404);
  const office: LatLng | null = group.office_lat != null && group.office_lng != null
    ? { lat: group.office_lat, lng: group.office_lng }
    : null;
  const walkLimit = (group.max_walk_minutes as number | null) ?? 15;
  const circle = office
    ? { center: { latitude: office.lat, longitude: office.lng }, radius: BIAS_RADIUS_M }
    : null;

  if (body.action === "travel") {
    const ids = Array.isArray(body.placeIds)
      ? [...new Set(body.placeIds.filter((n) => Number.isInteger(n)) as number[])]
      : [];
    if (ids.length === 0 || ids.length > MAX_TRAVEL_PLACES) {
      return json({ error: "invalid_request" }, 400);
    }
    if (!office) return json({ places: [] });
    const { data: rows, error } = await supabase
      .from("places")
      .select("id, lat, lng, walk_minutes")
      .eq("group_id", body.groupId)
      .in("id", ids)
      .not("lat", "is", null)
      .not("lng", "is", null);
    if (error) {
      console.error(error);
      return json({ error: "travel_unavailable" }, 502);
    }
    if (!rows?.length) return json({ places: [] });
    const points = rows.map((r) => ({ lat: r.lat as number, lng: r.lng as number }));
    const timeZone = (group.timezone as string | null) ?? "Europe/Istanbul";

    let walk: (number | null)[];
    let drive: (number | null)[];
    try {
      [walk, drive] = await Promise.all([
        routeMinutes(office, points, "WALK", timeZone, body.groupId as string),
        routeMinutes(office, points, "DRIVE", timeZone, body.groupId as string),
      ]);
    } catch (e) {
      console.error(e);
      return json({ error: "travel_unavailable" }, 502);
    }

    const keepWalk = body.keepWalk === true;
    const updated = [];
    for (const [i, row] of rows.entries()) {
      const change: Record<string, number> = {};
      if (walk[i] != null && (!keepWalk || row.walk_minutes == null)) {
        change.walk_minutes = walk[i]!;
      }
      if (drive[i] != null) change.drive_minutes = drive[i]!;
      if (Object.keys(change).length === 0) continue;
      const { error: e } = await supabase.from("places").update(change).eq("id", row.id);
      if (e) {
        console.error(e);
        continue;
      }
      updated.push({
        id: row.id,
        walkMinutes: change.walk_minutes ?? null,
        driveMinutes: change.drive_minutes ?? null,
      });
    }
    return json({ places: updated });
  }

  try {
    if (body.action === "search") {
      const query = typeof body.query === "string" ? body.query.trim() : "";
      if (query.length < 2 || query.length > 200) return json({ results: [] });
      const places = await google("searchText", {
        textQuery: query,
        languageCode: lang,
        regionCode: "TR",
        pageSize: SEARCH_RESULTS,
        ...(circle ? { locationBias: { circle } } : {}),
      }, body.groupId);
      return json({ results: places.map((p) => toResult(p, office, walkLimit)) });
    }
    if (body.action === "nearby") {
      // Without an office there is nothing to be "near".
      if (!circle) return json({ results: [] });
      const places = await google("searchNearby", {
        includedTypes: ["restaurant"],
        maxResultCount: NEARBY_RESULTS,
        rankPreference: "POPULARITY",
        languageCode: lang,
        regionCode: "TR",
        locationRestriction: { circle: { ...circle, radius: 1200 } },
      }, body.groupId);
      return json({ results: places.map((p) => toResult(p, office, walkLimit)) });
    }
    return json({ error: "invalid_request" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: "places_unavailable" }, 502);
  }
});
