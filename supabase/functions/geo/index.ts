// Address search and reverse geocoding for the office location step
// (design frame 29, F-90). Keeps the Google key on the server.
//
// POST { "action": "search", "query": "...", "lang": "tr", "near"?: {lat, lng} }
//   → { "results": [{ "name", "address", "lat", "lng" }] }
// POST { "action": "reverse", "lat": 39.92, "lng": 32.85, "lang": "tr" }
//   → { "label": "Kızılay, Çankaya" | null }
//
// Needs the secret GOOGLE_MAPS_API_KEY with Places API (New) and the
// Geocoding API enabled. Only signed-in users may call it.

import { createClient } from "npm:@supabase/supabase-js@2";
import { logUsage } from "../_shared/usage.ts";

const GOOGLE_KEY = Deno.env.get("GOOGLE_MAPS_API_KEY") ?? "";
const MAX_RESULTS = 5;

type LatLng = { lat: number; lng: number };

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function isLatLng(lat: unknown, lng: unknown): boolean {
  return typeof lat === "number" && typeof lng === "number" &&
    lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

function language(lang: unknown): string {
  return lang === "en" ? "en" : "tr";
}

async function search(query: string, lang: string, near?: LatLng) {
  const body: Record<string, unknown> = {
    textQuery: query,
    languageCode: lang,
    regionCode: "TR",
    pageSize: MAX_RESULTS,
  };
  if (near) {
    body.locationBias = {
      circle: { center: { latitude: near.lat, longitude: near.lng }, radius: 20000 },
    };
  }
  const res = await fetch("https://places.googleapis.com/v1/places:searchText", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": GOOGLE_KEY,
      "X-Goog-FieldMask": "places.displayName,places.formattedAddress,places.location",
    },
    body: JSON.stringify(body),
  });
  await logUsage({ provider: "google_places", operation: "geo_search", ok: res.ok });
  if (!res.ok) throw new Error(`places ${res.status}: ${await res.text()}`);
  const data = await res.json();
  // deno-lint-ignore no-explicit-any
  const places: any[] = data.places ?? [];
  return places
    .filter((p) => p.location)
    .map((p) => ({
      name: p.displayName?.text ?? p.formattedAddress ?? "",
      address: p.formattedAddress ?? "",
      lat: p.location.latitude,
      lng: p.location.longitude,
    }));
}

/// A short "neighbourhood, district" label, like "Kızılay, Çankaya".
async function reverse(lat: number, lng: number, lang: string) {
  const url = new URL("https://maps.googleapis.com/maps/api/geocode/json");
  url.searchParams.set("latlng", `${lat},${lng}`);
  url.searchParams.set("language", lang);
  url.searchParams.set("key", GOOGLE_KEY);
  const res = await fetch(url);
  const data = res.ok ? await res.json() : null;
  await logUsage({
    provider: "google_geocode",
    operation: "reverse",
    ok: res.ok && (data.status === "OK" || data.status === "ZERO_RESULTS"),
  });
  if (!res.ok) throw new Error(`geocode ${res.status}`);
  if (data.status !== "OK" && data.status !== "ZERO_RESULTS") {
    throw new Error(`geocode ${data.status}`);
  }
  // deno-lint-ignore no-explicit-any
  const components: any[] = data.results?.[0]?.address_components ?? [];
  const find = (...types: string[]) =>
    components.find((c) => types.some((t) => c.types?.includes(t)))?.long_name as
      | string
      | undefined;
  const area = find("neighborhood", "sublocality_level_1", "sublocality", "route");
  const district = find("administrative_area_level_2", "locality");
  const city = find("administrative_area_level_1");
  const parts = [area, district ?? city].filter((p): p is string => !!p);
  const unique = parts.filter((p, i) => parts.indexOf(p) === i);
  return unique.length > 0 ? unique.join(", ") : (data.results?.[0]?.formatted_address ?? null);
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

  if (!GOOGLE_KEY) return json({ error: "geo_unavailable" }, 503);

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid_request" }, 400);
  }
  const lang = language(body.lang);

  try {
    if (body.action === "search") {
      const query = typeof body.query === "string" ? body.query.trim() : "";
      if (query.length < 2 || query.length > 200) return json({ results: [] });
      const near = body.near as Partial<LatLng> | undefined;
      const results = await search(
        query,
        lang,
        near && isLatLng(near.lat, near.lng) ? (near as LatLng) : undefined,
      );
      return json({ results });
    }
    if (body.action === "reverse") {
      if (!isLatLng(body.lat, body.lng)) return json({ error: "invalid_location" }, 400);
      return json({ label: await reverse(body.lat as number, body.lng as number, lang) });
    }
    return json({ error: "invalid_request" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: "geo_unavailable" }, 502);
  }
});
