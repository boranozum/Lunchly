// The daily report email: table-based HTML with inline styles (what email
// clients render reliably), in the colours of the sign-in email
// (supabase/templates/otp_code.html), plus a plain-text version.

// deno-lint-ignore no-explicit-any
export type Metrics = Record<string, any>;
export type Row = { key: string; label: string; today: number; avg: number | null };

// Supabase Free plan limits.
export const DB_LIMIT_BYTES = 500 * 1024 * 1024;
export const STORAGE_LIMIT_BYTES = 1024 * 1024 * 1024;

export const mb = (bytes: number) => `${(bytes / 1024 / 1024).toFixed(1)} MB`;

export function storageBytes(m: Metrics): number {
  return Object.values(m.storage.buckets as Record<string, { bytes: number }>)
    .reduce((n, b) => n + Number(b.bytes), 0);
}

// Brand colours.
const C = {
  page: "#F7F5F0",
  card: "#FFFFFF",
  line: "#E6E1D7",
  text: "#1C1A17",
  muted: "#6B665D",
  faint: "#A39E94",
  accent: "#C2410C",
  accentDark: "#9A3412",
  accentSoft: "#FBEBDF",
  track: "#EFEBE3",
  up: "#15803D",
  upSoft: "#E7F4EA",
  down: "#B91C1C",
  downSoft: "#FBE9E9",
  warn: "#B45309",
  warnSoft: "#FEF3E2",
  warnLine: "#F5D9A8",
};
const FONT = "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif";

// Rows where fewer is better: their arrows are coloured the other way round.
const LOWER_IS_BETTER = new Set(["polls.no_decision", "votes.vetoes"]);

const API_NAMES: Record<string, string> = {
  "gemini.menu_read": "Gemini · menu reading",
  "gemini.menu_translate": "Gemini · menu translation",
  "gemini.daily_report": "Gemini · this report",
  "google_places.searchText": "Places · restaurant search",
  "google_places.searchNearby": "Places · nearby restaurants",
  "google_places.geo_search": "Places · address search",
  "google_routes.matrix_walk": "Routes · walking times",
  "google_routes.matrix_drive": "Routes · driving times",
  "google_geocode.reverse": "Geocoding · office label",
};

export const apiName = (provider: string, operation: string) =>
  API_NAMES[`${provider}.${operation}`] ?? `${provider} · ${operation}`;

const esc = (s: string | number) =>
  String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

/// Escapes, then turns Gemini's **bold** into <strong>.
const rich = (s: string) => esc(s).replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>");

const num = (n: number | null | undefined) =>
  n == null ? "–" : Number(n).toLocaleString("en-US", { maximumFractionDigits: 1 });

function longDate(date: string): string {
  return new Intl.DateTimeFormat("en-GB", {
    weekday: "long",
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "UTC",
  }).format(new Date(`${date}T00:00:00Z`));
}

/// "+107%" / "−40%" / "new" against the average, coloured by direction.
function delta(key: string, today: number, avg: number | null): string {
  if (avg == null || (today === 0 && avg === 0)) {
    return `<span style="color:${C.faint};font-size:12px;">–</span>`;
  }
  const diff = today - avg;
  if (Math.abs(diff) < 0.05) {
    return `<span style="color:${C.muted};font-size:12px;">same</span>`;
  }
  const good = LOWER_IS_BETTER.has(key) ? diff < 0 : diff > 0;
  const label = avg === 0 ? "new" : `${diff > 0 ? "+" : "−"}${Math.round(Math.abs(diff / avg) * 100)}%`;
  const arrow = diff > 0 ? "▲" : "▼";
  return `<span style="display:inline-block;padding:2px 8px;border-radius:999px;font-size:12px;font-weight:600;white-space:nowrap;color:${
    good ? C.up : C.down
  };background:${good ? C.upSoft : C.downSoft};">${arrow} ${label}</span>`;
}

const sectionTitle = (title: string) =>
  `<tr><td style="padding:28px 0 10px;font-size:12px;font-weight:700;letter-spacing:1.2px;text-transform:uppercase;color:${C.muted};">${
    esc(title)
  }</td></tr>`;

function kpi(label: string, value: string, sub: string, badge: string): string {
  return `<td class="kpi" width="25%" valign="top" style="padding:4px;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:${C.page};border-radius:12px;">
    <tr><td style="padding:14px 14px 0;font-size:12px;color:${C.muted};">${esc(label)}</td></tr>
    <tr><td style="padding:4px 14px 0;font-size:26px;font-weight:700;color:${C.text};line-height:1.2;">${value}</td></tr>
    <tr><td style="padding:2px 14px 0;font-size:12px;color:${C.muted};">${sub}</td></tr>
    <tr><td style="padding:8px 14px 14px;">${badge}</td></tr>
  </table>
</td>`;
}

/// A horizontal bar: [share, colour] segments filling 100%.
function bar(segments: [number, string][], height = 10): string {
  const cells = segments
    .filter(([share]) => share > 0)
    .map(([share, colour]) =>
      `<td width="${Math.max(1, Math.round(share * 100))}%" style="background:${colour};height:${height}px;line-height:${height}px;font-size:0;">&nbsp;</td>`
    )
    .join("");
  const used = segments.reduce((n, [share]) => n + (share > 0 ? Math.max(0.01, share) : 0), 0);
  // The empty part of the track (all of it when there is nothing to show).
  const rest = used < 0.995
    ? `<td style="background:${C.track};height:${height}px;line-height:${height}px;font-size:0;">&nbsp;</td>`
    : "";
  return `<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="border-radius:999px;overflow:hidden;background:${C.track};"><tr>${cells + rest}</tr></table>`;
}

function usageBar(label: string, used: number, limit: number): string {
  const share = Math.min(1, used / limit);
  const colour = share > 0.8 ? C.down : share > 0.6 ? C.warn : C.accent;
  return `<tr><td style="padding:6px 0 2px;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr>
    <td style="font-size:14px;color:${C.text};">${esc(label)}</td>
    <td align="right" style="font-size:13px;color:${C.muted};">${mb(used)} of ${mb(limit)} · ${(share * 100).toFixed(1)}%</td>
  </tr></table>
</td></tr>
<tr><td style="padding:4px 0 10px;">${bar([[share, colour]], 8)}</td></tr>`;
}

const legendDot = (colour: string, label: string, n: number) =>
  `<td style="padding:8px 16px 0 0;font-size:13px;color:${C.muted};white-space:nowrap;"><span style="display:inline-block;width:10px;height:10px;border-radius:5px;background:${colour};vertical-align:middle;"></span>&nbsp; ${
    esc(label)
  } <strong style="color:${C.text};">${n}</strong></td>`;

export function renderEmail(
  today: Metrics,
  rows: Row[],
  flags: string[],
  summary: string | null,
  generatedAt = new Date(),
): { subject: string; html: string; text: string } {
  const row = (key: string) => rows.find((r) => r.key === key)!;
  const bullets = (summary ?? "").split("\n")
    .map((l) => l.replace(/^\s*[-*•]\s*/, "").trim())
    .filter(Boolean);
  const p = today.polls;
  const v = today.votes;
  const participation = v.eligible > 0 ? Math.round((v.voters / v.eligible) * 100) : null;

  // --- Header ---------------------------------------------------------------
  const header = `<tr><td style="padding-bottom:20px;border-bottom:1px solid ${C.line};">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr>
    <td valign="middle"><img src="https://lunchlyapp.fyi/email/lunchly-logo-v1.png" width="144" height="32" alt="Lunchly" style="display:block;border:0;width:144px;height:32px;font-size:20px;font-weight:700;color:${C.accent};"></td>
    <td valign="middle" align="right" style="font-size:12px;font-weight:700;letter-spacing:1.2px;text-transform:uppercase;color:${C.accent};">Daily report</td>
  </tr></table>
  <div style="padding-top:18px;font-size:24px;font-weight:700;color:${C.text};">${esc(longDate(today.date))}</div>
  <div style="padding-top:4px;font-size:14px;color:${C.muted};">${num(today.users.total)} users · ${num(today.groups.total)} groups · compared with the 7 days before</div>
</td></tr>`;

  // --- KPI tiles --------------------------------------------------------------
  const ratingAvg = today.ratings.avg_stars;
  const tiles = `<tr><td style="padding-top:20px;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr>
    ${kpi("Voters", num(v.voters), participation == null ? "no polls" : `${participation}% of ${v.eligible} members`, delta("votes.voters", v.voters, row("votes.voters").avg))}
    ${kpi("Polls", num(p.total), p.total ? `${p.no_decision} without decision` : "none today", delta("polls.total", p.total, row("polls.total").avg))}
    ${kpi("Rating", ratingAvg == null ? "–" : `${Number(ratingAvg).toFixed(1)}<span style="font-size:18px;color:${C.accent};">★</span>`, `${today.ratings.count} rating${today.ratings.count === 1 ? "" : "s"}`, delta("ratings.count", today.ratings.count, row("ratings.count").avg))}
    ${kpi("New users", num(today.users.new), `${num(today.groups.joins)} group joins`, delta("users.new", today.users.new, row("users.new").avg))}
  </tr></table>
</td></tr>`;

  // --- Summary --------------------------------------------------------------
  const summaryBlock = bullets.length
    ? `${sectionTitle("Summary")}
<tr><td style="background:${C.accentSoft};border-radius:12px;padding:16px 18px;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0">
    ${bullets.map((b) => `<tr><td valign="top" width="16" style="padding:4px 0;font-size:15px;line-height:22px;color:${C.accent};">•</td><td style="padding:4px 0;font-size:15px;line-height:22px;color:${C.text};">${rich(b)}</td></tr>`).join("")}
  </table>
</td></tr>`
    : "";

  // --- Needs a look ---------------------------------------------------------
  const flagsBlock = flags.length
    ? `${sectionTitle("Needs a look")}
<tr><td style="background:${C.warnSoft};border:1px solid ${C.warnLine};border-radius:12px;padding:12px 18px;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0">
    ${flags.map((f) => `<tr><td valign="top" width="22" style="padding:5px 0;font-size:14px;line-height:20px;color:${C.warn};">⚠</td><td style="padding:5px 0;font-size:14px;line-height:20px;color:${C.text};">${esc(f)}</td></tr>`).join("")}
  </table>
</td></tr>`
    : `<tr><td style="padding-top:20px;"><table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr><td style="background:${C.upSoft};border-radius:12px;padding:12px 18px;font-size:14px;color:${C.up};">✓&nbsp; Nothing needs a look today.</td></tr></table></td></tr>`;

  // --- Polls ----------------------------------------------------------------
  const decided = p.cafeteria + p.outside + p.no_decision;
  const pollsBlock = decided > 0
    ? `${sectionTitle("How the polls ended")}
<tr><td>${bar([[p.cafeteria / decided, C.accentDark], [p.outside / decided, "#F59E0B"], [p.no_decision / decided, "#D6D0C4"]], 12)}</td></tr>
<tr><td><table role="presentation" cellspacing="0" cellpadding="0"><tr>
  ${legendDot(C.accentDark, "Cafeteria", p.cafeteria)}${legendDot("#F59E0B", "Outside", p.outside)}${legendDot("#D6D0C4", "No decision", p.no_decision)}
</tr></table></td></tr>
<tr><td style="padding-top:10px;font-size:13px;color:${C.muted};">${[
      `${p.bad_weather} with bad weather`,
      `${v.super_likes} super-like${v.super_likes === 1 ? "" : "s"}`,
      `${v.vetoes} veto${v.vetoes === 1 ? "" : "es"}`,
      p.manual ? `${p.manual} opened by hand` : null,
      p.forced_close ? `${p.forced_close} closed early by an admin` : null,
      p.open ? `${p.open} still open` : null,
    ].filter(Boolean).join(" · ")}</td></tr>`
    : "";

  // --- Activity table ---------------------------------------------------------
  const active = rows.filter((r) => r.today > 0 || (r.avg ?? 0) > 0);
  const th = (s: string, align = "right") =>
    `<td align="${align}" style="padding:0 0 8px;font-size:12px;color:${C.faint};border-bottom:1px solid ${C.line};">${s}</td>`;
  const activityBlock = `${sectionTitle("Activity")}
<tr><td>${
    active.length
      ? `<table role="presentation" width="100%" cellspacing="0" cellpadding="0">
  <tr>${th("", "left")}${th("Today")}${th("7-day avg")}${th("Change")}</tr>
  ${active.map((r) => `<tr>
    <td style="padding:9px 0;font-size:14px;color:${C.text};border-bottom:1px solid ${C.line};">${esc(r.label)}</td>
    <td align="right" style="padding:9px 0 9px 12px;font-size:14px;font-weight:700;color:${C.text};border-bottom:1px solid ${C.line};">${num(r.today)}</td>
    <td align="right" style="padding:9px 0 9px 12px;font-size:14px;color:${C.muted};border-bottom:1px solid ${C.line};">${num(r.avg)}</td>
    <td align="right" style="padding:9px 0 9px 12px;border-bottom:1px solid ${C.line};">${delta(r.key, r.today, r.avg)}</td>
  </tr>`).join("")}
</table>`
      : `<div style="font-size:14px;color:${C.muted};">A quiet day: no activity this week.</div>`
  }</td></tr>`;

  // --- Paid APIs --------------------------------------------------------------
  const api = today.api as {
    provider: string;
    operation: string;
    calls: number;
    units: number;
    failed: number;
    input_tokens: number | null;
    output_tokens: number | null;
  }[];
  const apiBlock = `${sectionTitle("Paid API calls")}
<tr><td>${
    api.length
      ? `<table role="presentation" width="100%" cellspacing="0" cellpadding="0">
  <tr>${th("", "left")}${th("Calls")}${th("Units")}${th("Tokens in / out")}</tr>
  ${api.map((a) => `<tr>
    <td style="padding:9px 0;font-size:14px;color:${C.text};border-bottom:1px solid ${C.line};">${esc(apiName(a.provider, a.operation))}${
        a.failed > 0 ? ` <span style="font-size:12px;font-weight:600;color:${C.down};">${a.failed} failed</span>` : ""
      }</td>
    <td align="right" style="padding:9px 0 9px 12px;font-size:14px;font-weight:700;color:${C.text};border-bottom:1px solid ${C.line};">${num(a.calls)}</td>
    <td align="right" style="padding:9px 0 9px 12px;font-size:14px;color:${C.muted};border-bottom:1px solid ${C.line};">${num(a.units)}</td>
    <td align="right" style="padding:9px 0 9px 12px;font-size:13px;color:${C.muted};border-bottom:1px solid ${C.line};white-space:nowrap;">${
        a.input_tokens == null ? "–" : `${num(a.input_tokens)} / ${num(a.output_tokens)}`
      }</td>
  </tr>`).join("")}
</table>`
      : `<div style="font-size:14px;color:${C.muted};">No paid API calls today.</div>`
  }</td></tr>`;

  // --- Resources --------------------------------------------------------------
  const buckets = Object.entries(today.storage.buckets as Record<string, { objects: number; bytes: number }>)
    .sort(([, a], [, b]) => Number(b.bytes) - Number(a.bytes))
    .map(([name, b]) => `${esc(name)} ${num(b.objects)} files (${mb(Number(b.bytes))})`);
  const resourcesBlock = `${sectionTitle("Resources")}
${usageBar("Database", Number(today.storage.db_bytes), DB_LIMIT_BYTES)}
${usageBar("File storage", storageBytes(today), STORAGE_LIMIT_BYTES)}
${buckets.length ? `<tr><td style="font-size:12px;color:${C.muted};padding-bottom:10px;">${buckets.join(" · ")}</td></tr>` : ""}
<tr><td style="font-size:13px;color:${C.muted};padding-top:4px;">
  Devices: <strong style="color:${C.text};">${num(today.users.devices_ios)}</strong> iOS, <strong style="color:${C.text};">${num(today.users.devices_android)}</strong> Android
  &nbsp;·&nbsp; Push: <strong style="color:${C.text};">${num(today.push.sent)}</strong> of ${num(today.push.jobs)} sent
  &nbsp;·&nbsp; Feedback: <strong style="color:${C.text};">${num(today.feedback.new)}</strong>${today.feedback.bugs ? ` (${today.feedback.bugs} bug${today.feedback.bugs === 1 ? "" : "s"})` : ""}
</td></tr>`;

  // --- Footer -------------------------------------------------------------------
  const time = new Intl.DateTimeFormat("en-GB", {
    hour: "2-digit",
    minute: "2-digit",
    timeZone: "Europe/Istanbul",
  }).format(generatedAt);
  const footer = `<tr><td style="padding-top:28px;"><div style="border-top:1px solid ${C.line};padding-top:16px;font-size:12px;line-height:18px;color:${C.faint};">
  Generated at ${time} (Turkey time). The summary is written by Gemini from the numbers below it; the numbers come straight from the database.<br>
  Sent automatically from noreply@lunchlyapp.fyi. Please don't reply.
</div></td></tr>`;

  const preheader = bullets[0] ?? (flags[0] ? `Needs a look: ${flags[0]}` : `${p.total} polls, ${v.voters} voters`);

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="supported-color-schemes" content="light">
<title>Lunchly daily report</title>
<style>
  @media (max-width: 620px) {
    .card-pad { padding: 22px 16px !important; }
    .kpi { display: inline-block !important; width: 50% !important; box-sizing: border-box; }
  }
</style>
</head>
<body style="margin:0;padding:0;background:${C.page};font-family:${FONT};color:${C.text};-webkit-text-size-adjust:100%;">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;color:${C.page};">${esc(preheader)}</div>
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:${C.page};">
  <tr><td align="center" style="padding:24px 12px;">
    <table role="presentation" width="600" cellspacing="0" cellpadding="0" style="width:100%;max-width:600px;background:${C.card};border:1px solid ${C.line};border-radius:16px;">
    <tr><td class="card-pad" style="padding:32px;">
    <table role="presentation" width="100%" cellspacing="0" cellpadding="0">
      ${header}
      ${tiles}
      ${summaryBlock}
      ${flagsBlock}
      ${pollsBlock}
      ${activityBlock}
      ${apiBlock}
      ${resourcesBlock}
      ${footer}
    </table>
    </td></tr>
    </table>
  </td></tr>
</table>
</body>
</html>`;

  const text = [
    `Lunchly daily report · ${longDate(today.date)}`,
    "",
    ...(bullets.length ? [...bullets.map((b) => `- ${b.replace(/\*\*/g, "")}`), ""] : []),
    ...(flags.length ? ["Needs a look:", ...flags.map((f) => `- ${f}`), ""] : []),
    `Polls: ${p.total} (${p.cafeteria} cafeteria, ${p.outside} outside, ${p.no_decision} no decision)`,
    `Voters: ${v.voters}${participation == null ? "" : ` of ${v.eligible} (${participation}%)`}`,
    "",
    ...rows.filter((r) => r.today > 0 || (r.avg ?? 0) > 0).map((r) => `${r.label}: ${num(r.today)} (avg ${num(r.avg)})`),
    "",
    `Database ${mb(Number(today.storage.db_bytes))} of ${mb(DB_LIMIT_BYTES)}, files ${mb(storageBytes(today))} of ${mb(STORAGE_LIMIT_BYTES)}`,
  ].join("\n");

  const subject = `Lunchly · ${longDate(today.date)}${flags.length ? ` · ${flags.length} to check` : ""}`;
  return { subject, html, text };
}
