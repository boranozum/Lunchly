// Weather for today's open polls (F-12, F-60, F-61), from Open-Meteo (free,
// no key) at each group's office. Stores the current conditions and the
// 12:00 forecast on the poll and decides "bad weather" from the group's
// thresholds, using the 12:00 forecast (lunchtime).
//
// Called by pg_cron (job "lunchly-weather", every 5 minutes) through
// private.call_edge_function, which sends the shared x-cron-secret header.
// A poll is refreshed when its weather is missing or older than 30 minutes.
//
// Secrets: CRON_SECRET (same value as the Vault secret "cron_secret").
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by the platform.

import { createClient } from "npm:@supabase/supabase-js@2";

const REFRESH_MS = 30 * 60 * 1000;

// WMO weather codes for snow and snow showers.
const SNOW = new Set([71, 73, 75, 77, 85, 86]);

type Sample = {
  temp: number;
  feels_like: number;
  precip: number;
  code: number;
};

type Group = {
  office_lat: number | null;
  office_lng: number | null;
  timezone: string;
  bad_weather_feels_like_min: number;
  bad_weather_feels_like_max: number;
  bad_weather_precip_mm_h: number;
  bad_weather_max_walk_minutes: number;
};

type PollRow = {
  id: number;
  weather: { fetched_at?: string } | null;
  groups: Group | null;
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/// F-61: feels-like outside [min, max], heavy enough rain, or snow.
export function isBad(s: Sample, g: Group): boolean {
  return s.feels_like < Number(g.bad_weather_feels_like_min) ||
    s.feels_like > Number(g.bad_weather_feels_like_max) ||
    s.precip >= Number(g.bad_weather_precip_mm_h) ||
    SNOW.has(s.code);
}

const VARS = "temperature_2m,apparent_temperature,precipitation,weather_code";

async function forecast(g: Group) {
  const url = new URL("https://api.open-meteo.com/v1/forecast");
  url.searchParams.set("latitude", String(g.office_lat));
  url.searchParams.set("longitude", String(g.office_lng));
  url.searchParams.set("current", VARS);
  url.searchParams.set("hourly", VARS);
  url.searchParams.set("timezone", g.timezone);
  url.searchParams.set("forecast_days", "1");
  const res = await fetch(url);
  if (!res.ok) throw new Error(`open-meteo: ${res.status}`);
  const body = await res.json();

  const current: Sample = {
    temp: body.current.temperature_2m,
    feels_like: body.current.apparent_temperature,
    precip: body.current.precipitation,
    code: body.current.weather_code,
  };
  const i = (body.hourly.time as string[]).findIndex((t) =>
    t.endsWith("T12:00")
  );
  const noon: Sample | null = i < 0 ? null : {
    temp: body.hourly.temperature_2m[i],
    feels_like: body.hourly.apparent_temperature[i],
    precip: body.hourly.precipitation[i],
    code: body.hourly.weather_code[i],
  };
  return { current, noon };
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return json({ error: "unauthorized" }, 401);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const { data, error } = await supabase
    .from("polls")
    .select(
      "id, weather, groups(office_lat, office_lng, timezone, " +
        "bad_weather_feels_like_min, bad_weather_feels_like_max, " +
        "bad_weather_precip_mm_h, bad_weather_max_walk_minutes)",
    )
    .eq("status", "open");
  if (error) {
    console.error(error);
    return json({ error: "read_failed" }, 500);
  }

  let updated = 0;
  for (const poll of (data ?? []) as unknown as PollRow[]) {
    const g = poll.groups;
    if (!g || g.office_lat == null || g.office_lng == null) continue;
    const last = poll.weather?.fetched_at;
    if (last && Date.now() - Date.parse(last) < REFRESH_MS) continue;

    try {
      const { current, noon } = await forecast(g);
      const bad = isBad(noon ?? current, g);
      const { error: rpcError } = await supabase.rpc("apply_weather", {
        p_poll_id: poll.id,
        p_weather: {
          fetched_at: new Date().toISOString(),
          current,
          noon,
          max_walk_bad: g.bad_weather_max_walk_minutes,
        },
        p_bad: bad,
      });
      if (rpcError) throw rpcError;
      updated++;
    } catch (e) {
      console.error(`poll ${poll.id}`, e);
    }
  }
  return json({ updated });
});
