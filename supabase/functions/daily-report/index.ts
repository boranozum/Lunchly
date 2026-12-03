// The daily report: the day's activity and resource usage, emailed every
// evening (pg_cron job "lunchly-daily-report", 18:00 Europe/Istanbul).
//
//   1. Numbers: public.daily_report_metrics for the day and the 7 days before
//      (plain SQL, so they are exact).
//   2. Checks: changes against the 7-day average and fixed alerts (stuck
//      pushes, failed API calls, polls still open, storage near the plan
//      limit), in code below.
//   3. Summary: Gemini turns the numbers and checks into a few sentences. If
//      Gemini fails, the email goes out without them.
//   4. Email through Resend, sent once per day (public.start_daily_report).
//
// POST with the x-cron-secret header. Optional body:
//   { "date": "2026-12-01" }   another day (local Europe/Istanbul date)
//   { "force": true }          send again even if already sent
//   { "dryRun": true }         return the report as JSON; no email, no record
//
// Secrets: CRON_SECRET, GEMINI_API_KEY, REPORT_RESEND_API_KEY (falls back to
// RESEND_API_KEY), and REPORT_EMAIL (the recipient; FEEDBACK_NOTIFY_EMAIL is
// used when it's not set). Optional:
// REPORT_LANG ("en" or "tr", default "en"), GEMINI_MODEL.
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by the platform.

import { createClient } from "npm:@supabase/supabase-js@2";
import { geminiTokens, logUsage } from "../_shared/usage.ts";
import {
  apiName,
  DB_LIMIT_BYTES,
  mb,
  type Metrics,
  renderEmail,
  type Row,
  STORAGE_LIMIT_BYTES,
  storageBytes,
} from "./email.ts";

const DEFAULT_MODEL = "gemini-3.5-flash-lite";
const TIME_ZONE = "Europe/Istanbul";
const HISTORY_DAYS = 7;


function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/// Today's date in Turkey, as YYYY-MM-DD.
export function localToday(now = new Date()): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone: TIME_ZONE }).format(now);
}

export function addDays(date: string, days: number): string {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

// The numbers compared with the week before: [path in the metrics, label].
const TRACKED: [string, string][] = [
  ["users.new", "New users"],
  ["groups.new", "New groups"],
  ["groups.joins", "Group joins"],
  ["polls.total", "Polls"],
  ["polls.no_decision", "Polls without a decision"],
  ["votes.voters", "Voters"],
  ["votes.step1", "Step 1 votes"],
  ["votes.approvals", "Approvals"],
  ["votes.vetoes", "Vetoes"],
  ["ratings.count", "Ratings"],
  ["menus.published", "Menus published"],
  ["menus.reads", "Menu reads (Gemini)"],
  ["push.jobs", "Push jobs"],
  ["feedback.new", "Feedback"],
  ["api_calls", "Paid API calls"],
];

function value(m: Metrics, path: string): number {
  if (path === "api_calls") {
    return (m.api as { calls: number }[]).reduce((n, a) => n + Number(a.calls), 0);
  }
  const v = path.split(".").reduce((o, k) => o?.[k], m);
  return Number(v ?? 0);
}

export function compare(today: Metrics, history: Metrics[]): Row[] {
  return TRACKED.map(([key, label]) => ({
    key,
    label,
    today: value(today, key),
    avg: history.length
      ? Math.round((history.reduce((n, m) => n + value(m, key), 0) / history.length) * 10) / 10
      : null,
  }));
}

/// Things worth a look, in plain words.
export function checks(today: Metrics, rows: Row[], isToday: boolean): string[] {
  const out: string[] = [];
  for (const r of rows) {
    if (r.avg == null) continue;
    const diff = r.today - r.avg;
    // Big enough to matter in a small app: at least 3 and at least half the average.
    if (Math.abs(diff) >= 3 && Math.abs(diff) >= r.avg * 0.5) {
      out.push(`${r.label}: ${r.today} (7-day average ${r.avg})`);
    }
  }
  if (isToday && today.polls.open > 0) {
    out.push(`${today.polls.open} poll(s) still open at report time`);
  }
  if (isToday && today.push.pending > 0) {
    out.push(`${today.push.pending} push job(s) not sent`);
  }
  if (today.feedback.notion_stuck > 0) {
    out.push(`${today.feedback.notion_stuck} feedback item(s) failed to copy to Notion`);
  }
  for (const a of today.api as { provider: string; operation: string; calls: number; failed: number }[]) {
    if (a.failed > 0) out.push(`${apiName(a.provider, a.operation)}: ${a.failed} of ${a.calls} calls failed`);
  }
  const db = Number(today.storage.db_bytes);
  if (db > DB_LIMIT_BYTES * 0.8) out.push(`Database at ${mb(db)} of the ${mb(DB_LIMIT_BYTES)} limit`);
  const files = storageBytes(today);
  if (files > STORAGE_LIMIT_BYTES * 0.8) {
    out.push(`File storage at ${mb(files)} of the ${mb(STORAGE_LIMIT_BYTES)} limit`);
  }
  return out;
}


// ---------------------------------------------------------------------------
// Summary (Gemini)
// ---------------------------------------------------------------------------
async function summarize(
  today: Metrics,
  rows: Row[],
  flags: string[],
  lang: string,
): Promise<string | null> {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) return null;
  const model = Deno.env.get("GEMINI_MODEL") || DEFAULT_MODEL;
  const prompt = `You write the daily report for Lunchly, a small app where office groups vote on where to eat lunch. The reader is the app's developer.

Write ${lang === "tr" ? "in Turkish" : "in English"}: 2 to 4 short bullet points starting with "- ", nothing else.

The email already shows the checks and a table of every number against its 7-day average, so don't restate them. Instead tell the story of the day: how many of the eligible members voted, how the polls ended (cafeteria, outside, no decision) and how weather played in, ratings, and the one or two changes that matter most. Each bullet says something new. Use only the numbers given; don't invent causes; say plainly when the day was quiet. A weekend or holiday with no polls is normal.

Day: ${today.date}
Compared with the 7-day average: ${JSON.stringify(rows.map(({ label, today, avg }) => ({ label, today, avg })))}
Checks: ${JSON.stringify(flags)}
All numbers: ${JSON.stringify(today)}`;

  try {
    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({
          contents: [{ role: "user", parts: [{ text: prompt }] }],
          generationConfig: { thinkingConfig: { thinkingLevel: "LOW" } },
        }),
      },
    );
    if (!res.ok) {
      console.error(`gemini ${res.status}: ${await res.text()}`);
      await logUsage({ provider: "gemini", operation: "daily_report", ok: false });
      return null;
    }
    const body = await res.json();
    await logUsage({ provider: "gemini", operation: "daily_report", ...geminiTokens(body) });
    const text = (body.candidates?.[0]?.content?.parts ?? [])
      .map((p: { text?: string; thought?: boolean }) => (p.thought ? "" : p.text ?? ""))
      .join("")
      .trim();
    return text || null;
  } catch (e) {
    console.error("gemini:", e instanceof Error ? e.message : String(e));
    return null;
  }
}

// ---------------------------------------------------------------------------
// Email
// ---------------------------------------------------------------------------
async function sendEmail(apiKey: string, to: string, mail: { subject: string; html: string; text: string }) {
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({ from: "Lunchly <noreply@lunchlyapp.fyi>", to: [to], ...mail }),
  });
  if (!res.ok) throw new Error(`resend ${res.status}: ${await res.text()}`);
}

// ---------------------------------------------------------------------------
Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return json({ error: "unauthorized" }, 401);
  }

  let body: { date?: unknown; force?: unknown; dryRun?: unknown } = {};
  try {
    body = await req.json();
  } catch {
    // No body: today's report.
  }
  const today = localToday();
  const date = typeof body.date === "string" && /^\d{4}-\d{2}-\d{2}$/.test(body.date) ? body.date : today;
  const dryRun = body.dryRun === true;

  // A key of its own, so it can be revoked without touching feedback emails.
  const resendKey = Deno.env.get("REPORT_RESEND_API_KEY") || Deno.env.get("RESEND_API_KEY");
  const to = Deno.env.get("REPORT_EMAIL") || Deno.env.get("FEEDBACK_NOTIFY_EMAIL");
  if (!dryRun && (!resendKey || !to)) return json({ error: "report_not_configured" }, 503);

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  if (!dryRun) {
    const { data: go, error } = await admin.rpc("start_daily_report", {
      p_date: date,
      p_force: body.force === true,
    });
    if (error) {
      console.error("start_daily_report:", error.message);
      return json({ error: "start_failed" }, 500);
    }
    if (!go) return json({ skipped: "already_sent", date });
  }

  let metrics: Metrics | null = null;
  try {
    const days = [date, ...Array.from({ length: HISTORY_DAYS }, (_, i) => addDays(date, -(i + 1)))];
    const results = await Promise.all(
      days.map((d) => admin.rpc("daily_report_metrics", { p_date: d })),
    );
    const failed = results.find((r) => r.error);
    if (failed) throw new Error(`daily_report_metrics: ${failed.error!.message}`);
    const [first, ...history] = results.map((r) => r.data as Metrics);
    metrics = first;

    const rows = compare(metrics, history);
    const flags = checks(metrics, rows, date === today);
    const summary = await summarize(metrics, rows, flags, Deno.env.get("REPORT_LANG") === "tr" ? "tr" : "en");
    const mail = renderEmail(metrics, rows, flags, summary);

    if (dryRun) return json({ date, summary, flags, rows, metrics, ...mail });

    await sendEmail(resendKey!, to!, mail);
    await admin.rpc("finish_daily_report", { p_date: date, p_metrics: metrics, p_summary: summary });
    return json({ sent: true, date, flags: flags.length, summary: summary != null });
  } catch (e) {
    const message = e instanceof Error ? e.message : String(e);
    console.error("daily report:", message);
    if (!dryRun) {
      await admin.rpc("finish_daily_report", { p_date: date, p_metrics: metrics, p_error: message });
    }
    return json({ error: "report_failed" }, 500);
  }
});
