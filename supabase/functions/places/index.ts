// Restaurant search near a group's office, for adding places to the group's
// list (F-42, design board 44). Keeps the Google key on the server.
//
// POST { "action": "search", "groupId": "...", "query": "köfte", "lang": "tr" }
// POST { "action": "nearby", "groupId": "...", "lang": "tr" }   // popular places close by
//   → { "results": [{ googlePlaceId, name, cuisine, address, rating,
//                     priceLevel, lat, lng, distanceMeters, walkMinutes }] }
//
// Only members of the group may call it (the group row is read with the
// caller's token, so RLS decides). Walking time is an estimate from the
// straight-line distance (F-42 allows this): distance × 1.3 for streets, at
// 80 m per minute.
//
// Needs the secret GOOGLE_MAPS_API_KEY with Places API (New) enabled (the same
// key the `geo` function uses).

import { createClient } from "npm:@supabase/supabase-js@2";

const GOOGLE_KEY = Deno.env.get("GOOGLE_MAPS_API_KEY") ?? "";
const SEARCH_RESULTS = 8;
const NEARBY_RESULTS = 10;
const BIAS_RADIUS_M = 2000;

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

export function walkMinutes(meters: number): number {
  return Math.min(120, Math.max(1, Math.ceil((meters * 1.3) / 80)));
}

const PRICE: Record<string, number> = {
  PRICE_LEVEL_FREE: 1,
  PRICE_LEVEL_INEXPENSIVE: 1,
  PRICE_LEVEL_MODERATE: 2,
  PRICE_LEVEL_EXPENSIVE: 3,
  PRICE_LEVEL_VERY_EXPENSIVE: 4,
};

// deno-lint-ignore no-explicit-any
function toResult(p: any, office: LatLng | null) {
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
  };
}

async function google(path: string, body: unknown) {
  const res = await fetch(`https://places.googleapis.com/v1/places:${path}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": GOOGLE_KEY,
      "X-Goog-FieldMask": FIELDS,
    },
    body: JSON.stringify(body),
  });
  if (!res.ok) throw new Error(`places ${path} ${res.status}: ${await res.text()}`);
  // deno-lint-ignore no-explicit-any
  return ((await res.json()).places ?? []) as any[];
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
    .select("office_lat, office_lng")
    .eq("id", body.groupId)
    .maybeSingle();
  if (!group) return json({ error: "group_not_found" }, 404);
  const office: LatLng | null = group.office_lat != null && group.office_lng != null
    ? { lat: group.office_lat, lng: group.office_lng }
    : null;
  const circle = office
    ? { center: { latitude: office.lat, longitude: office.lng }, radius: BIAS_RADIUS_M }
    : null;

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
      });
      return json({ results: places.map((p) => toResult(p, office)) });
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
      });
      return json({ results: places.map((p) => toResult(p, office)) });
    }
    return json({ error: "invalid_request" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: "places_unavailable" }, 502);
  }
});
