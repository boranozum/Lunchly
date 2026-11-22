// Sends queued push notifications (F-70 – F-73, F-81) through FCM HTTP v1.
//
// Called by pg_cron (job "lunchly-push", every minute, only when something is
// queued) through private.call_edge_function with the x-cron-secret header.
// Jobs, recipients and their languages come from claim_push_jobs(); tokens
// FCM rejects as gone are removed through finish_push_jobs().
//
// Secrets:
//   CRON_SECRET          same value as the Vault secret "cron_secret"
//   FCM_SERVICE_ACCOUNT  the Firebase service account JSON
// Without FCM_SERVICE_ACCOUNT nothing is claimed; queued jobs expire unsent.

import { createClient } from "npm:@supabase/supabase-js@2";
import { type Job, messageFor } from "./messages.ts";

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// ---------------------------------------------------------------------------
// Google OAuth: a signed JWT (RS256) exchanged for an access token, cached
// while the function instance stays warm.
// ---------------------------------------------------------------------------
let cached: { token: string; expires: number } | null = null;

const b64url = (data: ArrayBuffer | Uint8Array | string) => {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

async function accessToken(sa: ServiceAccount): Promise<string> {
  if (cached && cached.expires > Date.now() + 60_000) return cached.token;

  const pem = sa.private_key
    .replace(/-----[^-]+-----/g, "")
    .replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const now = Math.floor(Date.now() / 1000);
  const unsigned = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." +
    b64url(JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }));
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${b64url(signature)}`,
    }),
  });
  if (!res.ok) throw new Error(`oauth ${res.status}: ${await res.text()}`);
  const body = await res.json();
  cached = {
    token: body.access_token,
    expires: Date.now() + body.expires_in * 1000,
  };
  return cached.token;
}

// ---------------------------------------------------------------------------
// FCM
// ---------------------------------------------------------------------------
type SendResult = "sent" | "dead" | "failed";

async function send(
  sa: ServiceAccount,
  token: string,
  job: Job,
  locale: string,
): Promise<SendResult> {
  const { title, body } = messageFor(job, locale);
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${await accessToken(sa)}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          // Devices now register Firebase Installation IDs (FIDs); rows from
          // older app versions still hold "<FID>:..." registration tokens.
          ...(token.includes(":") ? { token } : { fid: token }),
          notification: { title, body },
          data: {
            kind: job.kind,
            group_id: job.group_id,
            poll_id: String(job.poll_id),
          },
          android: {
            priority: "high",
            // A newer notification of the same kind replaces the older one.
            notification: { tag: `${job.kind}-${job.group_id}` },
          },
          apns: { payload: { aps: { sound: "default" } } },
        },
      }),
    },
  );
  if (res.ok) return "sent";

  const text = await res.text();
  // The app was uninstalled, or the token or FID was replaced.
  if (
    res.status === 404 || text.includes("UNREGISTERED") ||
    (res.status === 400 && text.includes("registration token"))
  ) {
    return "dead";
  }
  console.error(`fcm ${res.status} for job ${job.id}: ${text}`);
  return "failed";
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return json({ error: "unauthorized" }, 401);
  }

  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return json({ error: "fcm_not_configured" }, 503);
  let sa: ServiceAccount;
  try {
    sa = JSON.parse(raw);
  } catch {
    return json({ error: "fcm_not_configured" }, 503);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const { data, error } = await supabase.rpc("claim_push_jobs");
  if (error) {
    console.error(error);
    return json({ error: "claim_failed" }, 500);
  }

  const jobs = (data ?? []) as Job[];
  const dead: string[] = [];
  let sent = 0;
  let failed = 0;
  for (const job of jobs) {
    const results = await Promise.all(
      job.recipients.map(async (r) => {
        try {
          const result = await send(sa, r.token, job, r.locale);
          if (result === "dead") dead.push(r.token);
          return result;
        } catch (e) {
          console.error(`job ${job.id}`, e);
          return "failed" as const;
        }
      }),
    );
    sent += results.filter((r) => r === "sent").length;
    failed += results.filter((r) => r === "failed").length;
  }

  if (jobs.length > 0) {
    const { error: finishError } = await supabase.rpc("finish_push_jobs", {
      p_ids: jobs.map((j) => j.id),
      p_dead_tokens: dead,
    });
    if (finishError) console.error(finishError);
  }
  return json({ jobs: jobs.length, sent, failed, removed: dead.length });
});
