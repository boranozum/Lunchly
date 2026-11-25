// Copies tester feedback (private.app_feedback) to the Notion database
// "Geri bildirimler", and moves Notion pages to the trash when their
// feedback is deleted (account deletion). See the feedback_notion_sync
// migration for the queue and the schedule.
//
// Called with the shared x-cron-secret header by private.call_edge_function:
// right after new feedback or a deletion (triggers), and every 10 minutes
// while anything is waiting (pg_cron job "lunchly-feedback-notion").
//
// Secrets: NOTION_TOKEN (the "Lunchly Feedback" connection's API token, with
// access to the database), NOTION_FEEDBACK_DB (database id), CRON_SECRET.
// Optional: RESEND_API_KEY and FEEDBACK_NOTIFY_EMAIL. When both are set, each
// new Notion page is also announced by email (sent once, after the page is
// saved; a failed email is logged, not retried, so nobody gets duplicates).
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by the platform.

import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

const NOTION = "https://api.notion.com/v1";
const NOTION_VERSION = "2022-06-28";
const BUCKET = "feedback";

type Feedback = {
  id: number;
  kind: "bug" | "idea" | "other";
  message: string;
  created_at: string;
  author: string;
  group_name: string | null;
  context: Record<string, string>;
  screenshot_path: string | null;
};

const KIND: Record<Feedback["kind"], string> = {
  bug: "Hata",
  idea: "Öneri",
  other: "Diğer",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

class NotionError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

async function notion(
  token: string,
  path: string,
  init: { method: string; body?: unknown },
) {
  const res = await fetch(`${NOTION}${path}`, {
    method: init.method,
    headers: {
      "Authorization": `Bearer ${token}`,
      "Notion-Version": NOTION_VERSION,
      "Content-Type": "application/json",
    },
    body: init.body === undefined ? undefined : JSON.stringify(init.body),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new NotionError(res.status, `${res.status} ${data.code ?? ""}: ${data.message ?? ""}`);
  }
  return data;
}

const text = (content: string) =>
  content ? [{ type: "text", text: { content: content.slice(0, 2000) } }] : [];

/// First line of the message, at most 80 characters.
export function summary(message: string): string {
  const line = message.split("\n").find((l) => l.trim())?.trim() ?? "";
  return line.length > 80 ? `${line.slice(0, 79).trimEnd()}…` : line;
}

/// "Google Pixel 8 · Android 15"
export function deviceLine(ctx: Record<string, string>): string {
  const os = ctx.platform === "ios" ? "iOS" : ctx.platform === "android" ? "Android" : ctx.platform ?? "";
  return [ctx.device, `${os} ${ctx.os_version ?? ""}`.trim()].filter(Boolean).join(" · ");
}

/// Uploads the screenshot from Storage to Notion and returns the upload id.
async function uploadScreenshot(
  admin: SupabaseClient,
  token: string,
  path: string,
): Promise<{ id: string; name: string }> {
  const { data: blob, error } = await admin.storage.from(BUCKET).download(path);
  if (error || !blob) throw new Error(`screenshot download: ${error?.message}`);
  const name = path.split("/").pop()!;
  const contentType = name.endsWith(".png") ? "image/png" : "image/jpeg";

  const upload = await notion(token, "/file_uploads", {
    method: "POST",
    body: { filename: name, content_type: contentType },
  });
  const form = new FormData();
  form.append("file", new Blob([await blob.arrayBuffer()], { type: contentType }), name);
  const res = await fetch(`${NOTION}/file_uploads/${upload.id}/send`, {
    method: "POST",
    headers: { "Authorization": `Bearer ${token}`, "Notion-Version": NOTION_VERSION },
    body: form,
  });
  if (!res.ok) throw new NotionError(res.status, `upload ${res.status}: ${await res.text()}`);
  return { id: upload.id, name };
}

async function createPage(
  admin: SupabaseClient,
  token: string,
  databaseId: string,
  f: Feedback,
): Promise<{ id: string; url: string }> {
  const ctx = f.context ?? {};
  const properties: Record<string, unknown> = {
    "Özet": { title: text(summary(f.message)) },
    "Tür": { select: { name: KIND[f.kind] } },
    "Durum": { status: { name: "Yeni" } },
    "Mesaj": { rich_text: text(f.message) },
    "Gönderen": { rich_text: text(f.author) },
    "Grup": { rich_text: text(f.group_name ?? "") },
    "Sürüm": {
      rich_text: text(ctx.app_version ? `${ctx.app_version} (${ctx.build ?? "?"})` : ""),
    },
    "Cihaz": { rich_text: text(deviceLine(ctx)) },
    "Gönderildi": { date: { start: f.created_at } },
    "Supabase ID": { number: f.id },
  };
  if (ctx.platform === "android" || ctx.platform === "ios") {
    properties["Platform"] = { select: { name: ctx.platform === "ios" ? "iOS" : "Android" } };
  }
  if (f.screenshot_path) {
    const file = await uploadScreenshot(admin, token, f.screenshot_path);
    properties["Ekran görüntüsü"] = {
      files: [{ type: "file_upload", file_upload: { id: file.id }, name: file.name }],
    };
  }

  const page = await notion(token, "/pages", {
    method: "POST",
    body: {
      parent: { database_id: databaseId },
      properties,
      // The full message in the body too, where it's easier to read.
      children: [{ object: "block", type: "paragraph", paragraph: { rich_text: text(f.message) } }],
    },
  });
  return { id: page.id, url: page.url };
}

const escapeHtml = (s: string) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

/// Emails the notify address about a new feedback page, through Resend.
async function sendNotification(
  apiKey: string,
  to: string,
  f: Feedback,
  pageUrl: string,
): Promise<void> {
  const ctx = f.context ?? {};
  const rows: [string, string][] = [
    ["Tür", KIND[f.kind]],
    ["Gönderen", f.author],
    ["Grup", f.group_name ?? ""],
    ["Sürüm", ctx.app_version ? `${ctx.app_version} (${ctx.build ?? "?"})` : ""],
    ["Cihaz", deviceLine(ctx)],
    ["Ekran görüntüsü", f.screenshot_path ? "Var" : ""],
  ];
  const table = rows
    .filter(([, v]) => v)
    .map(([k, v]) =>
      `<tr><td style="padding:2px 12px 2px 0;color:#666">${k}</td><td>${escapeHtml(v)}</td></tr>`
    )
    .join("");
  const html = `<p style="white-space:pre-wrap;font-size:15px">${escapeHtml(f.message)}</p>
<table style="font-size:13px;margin:16px 0">${table}</table>
<p><a href="${escapeHtml(pageUrl)}">Notion'da aç</a></p>`;
  const plain = [
    f.message,
    "",
    ...rows.filter(([, v]) => v).map(([k, v]) => `${k}: ${v}`),
    "",
    pageUrl,
  ].join("\n");

  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      from: "Lunchly <noreply@lunchlyapp.fyi>",
      to: [to],
      subject: `Yeni geri bildirim (${KIND[f.kind]}): ${summary(f.message)}`,
      html,
      text: plain,
    }),
  });
  if (!res.ok) throw new Error(`resend ${res.status}: ${await res.text()}`);
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return json({ error: "unauthorized" }, 401);
  }
  const token = Deno.env.get("NOTION_TOKEN");
  const databaseId = Deno.env.get("NOTION_FEEDBACK_DB");
  if (!token || !databaseId) return json({ error: "notion_not_configured" }, 500);
  const resendKey = Deno.env.get("RESEND_API_KEY");
  const notifyTo = Deno.env.get("FEEDBACK_NOTIFY_EMAIL");

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  const result = { created: 0, failed: 0, emailed: 0, emailFailed: 0, trashed: 0, trashFailed: 0 };

  // 1. New feedback → Notion pages.
  const { data: rows, error } = await admin.rpc("claim_feedback_for_notion", { p_limit: 10 });
  if (error) {
    console.error("claim_feedback_for_notion:", error.message);
    return json({ error: "claim_failed" }, 500);
  }
  for (const f of (rows ?? []) as Feedback[]) {
    let page: { id: string; url: string };
    try {
      page = await createPage(admin, token, databaseId, f);
      await admin.rpc("finish_feedback_notion", { p_id: f.id, p_page_id: page.id });
      result.created++;
    } catch (e) {
      const message = e instanceof Error ? e.message : String(e);
      console.error(`feedback ${f.id}:`, message);
      await admin.rpc("finish_feedback_notion", { p_id: f.id, p_error: message });
      result.failed++;
      continue;
    }
    // The page is saved, so this feedback won't be claimed again: one email.
    if (resendKey && notifyTo) {
      try {
        await sendNotification(resendKey, notifyTo, f, page.url);
        result.emailed++;
      } catch (e) {
        console.error(`feedback ${f.id} email:`, e instanceof Error ? e.message : String(e));
        result.emailFailed++;
      }
    }
  }

  // 2. Deleted feedback → Notion trash.
  const { data: trash } = await admin.rpc("notion_trash_queue", { p_limit: 20 });
  for (const pageId of (trash ?? []) as string[]) {
    try {
      await notion(token, `/pages/${pageId}`, { method: "PATCH", body: { archived: true } });
      await admin.rpc("finish_notion_trash", { p_page_id: pageId });
      result.trashed++;
    } catch (e) {
      // Already gone from Notion: nothing left to delete.
      if (e instanceof NotionError && e.status === 404) {
        await admin.rpc("finish_notion_trash", { p_page_id: pageId });
        result.trashed++;
        continue;
      }
      const message = e instanceof Error ? e.message : String(e);
      console.error(`trash ${pageId}:`, message);
      await admin.rpc("finish_notion_trash", { p_page_id: pageId, p_error: message });
      result.trashFailed++;
    }
  }

  return json(result);
});
