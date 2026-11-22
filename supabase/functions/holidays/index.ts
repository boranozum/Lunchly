// Imports Turkish public holidays (F-93) from Nager.Date into public.holidays:
// this year and next, so the coming year is always known (including the
// Ramazan and Kurban Bayramı dates, which move each year).
//
// Called by pg_cron (job "lunchly-holidays", monthly) through
// private.call_edge_function, which sends the shared x-cron-secret header.
// Safe to run any number of times.
//
// Secrets: CRON_SECRET (same value as the Vault secret "cron_secret").
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by the platform.

import { createClient } from "npm:@supabase/supabase-js@2";

const COUNTRY = "TR";

type NagerHoliday = {
  date: string;
  localName: string;
  name: string;
  types?: string[];
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

async function fetchYear(year: number) {
  const res = await fetch(
    `https://date.nager.at/api/v3/PublicHolidays/${year}/${COUNTRY}`,
  );
  if (!res.ok) throw new Error(`nager ${year}: ${res.status}`);
  const days = (await res.json()) as NagerHoliday[];
  // Not-yet-confirmed religious holidays come as "... (Tentative Date)";
  // the monthly re-import picks up any change once they're confirmed.
  const clean = (name: string) => name.replace(/\s*\(Tentative Date\)/i, "");
  return days
    .filter((d) => !d.types || d.types.includes("Public"))
    .map((d) => ({ ...d, localName: clean(d.localName), name: clean(d.name) }));
}

/// One row per date; two holidays on the same day share it, names joined
/// (e.g. 19 May 2027: Youth Day and the 4th day of Kurban Bayramı).
export function byDate(days: NagerHoliday[]) {
  const rows = new Map<string, { date: string; name_tr: string; name_en: string }>();
  for (const d of days) {
    const row = rows.get(d.date);
    if (row) {
      row.name_tr += " · " + d.localName;
      row.name_en += " · " + d.name;
    } else {
      rows.set(d.date, { date: d.date, name_tr: d.localName, name_en: d.name });
    }
  }
  return [...rows.values()];
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return json({ error: "unauthorized" }, 401);
  }

  const year = new Date().getUTCFullYear();
  let rows;
  try {
    rows = byDate([...(await fetchYear(year)), ...(await fetchYear(year + 1))]);
  } catch (e) {
    console.error(e);
    return json({ error: "holidays_unavailable" }, 502);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const { data, error } = await supabase.rpc("import_holidays", {
    p_rows: rows,
  });
  if (error) {
    console.error(error);
    return json({ error: "import_failed" }, 500);
  }
  return json({ fetched: rows.length, changed: data });
});
