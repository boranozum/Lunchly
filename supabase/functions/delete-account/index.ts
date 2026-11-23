// Deletes the signed-in user's account (App Store 5.1.1(v), Google Play).
//
// POST, signed in (user JWT), no body:
//   200 { "deleted": true }
//   409 { "error": "last_admin", "group_ids": ["..."] }  hand over admin first
//   401 { "error": "not_authenticated" }
//   500 { "error": "account_delete_failed" }
//
// Steps, in this order so a blocked or failed call changes as little as
// possible, and a retry can finish the job:
//   1. delete_my_account() as the user: the last-admin check, groups the user
//      was alone in, and the profile row with everything that hangs off it
//      (one transaction; see the account_deletion migration). Idempotent.
//   2. Profile photos in the `avatars` bucket and feedback screenshots in the
//      `feedback` bucket (both `<user id>/...`), through the Storage API with
//      the service role (SQL deletes on storage are blocked).
//   3. The auth user, through the Auth admin API (sessions and identities go
//      with it).
//
// SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are provided
// by the platform. No other secrets.

import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

// Buckets with a folder per user, emptied when the account goes.
const USER_BUCKETS = ["avatars", "feedback"];

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// Removes every object under `<userId>/` in a bucket. Files sit directly in
// the user's folder; list again until it's empty.
async function removeUserFolder(
  admin: SupabaseClient,
  bucket: string,
  userId: string,
) {
  for (let round = 0; round < 20; round++) {
    const { data, error } = await admin.storage
      .from(bucket)
      .list(userId, { limit: 100 });
    if (error) throw error;
    const paths = (data ?? [])
      .filter((o) => o.id !== null) // folders have no id
      .map((o) => `${userId}/${o.name}`);
    if (paths.length === 0) return;
    const { error: removeError } = await admin.storage.from(bucket).remove(paths);
    if (removeError) throw removeError;
  }
  throw new Error(`${bucket} not emptied`);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const authHeader = req.headers.get("Authorization") ?? "";
  const asUser = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // Who is asking: verified by Auth, not just decoded.
  const token = authHeader.replace(/^Bearer\s+/i, "");
  const { data: userData, error: userError } = await asUser.auth.getUser(token);
  const userId = userData?.user?.id;
  if (userError || !userId) return json({ error: "not_authenticated" }, 401);

  // 1. Database, as the user.
  const { error: dbError } = await asUser.rpc("delete_my_account");
  if (dbError) {
    if (dbError.message === "last_admin") {
      const groupIds = (dbError.details ?? "").split(",").filter(Boolean);
      return json({ error: "last_admin", group_ids: groupIds }, 409);
    }
    console.error("delete_my_account failed:", dbError.message);
    return json({ error: "account_delete_failed" }, 500);
  }

  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    // 2. Profile photos and feedback screenshots.
    for (const bucket of USER_BUCKETS) {
      await removeUserFolder(admin, bucket, userId);
    }

    // 3. Auth user.
    const { error: authError } = await admin.auth.admin.deleteUser(userId);
    if (authError) throw authError;
  } catch (e) {
    console.error("account delete failed:", e instanceof Error ? e.message : e);
    return json({ error: "account_delete_failed" }, 500);
  }

  return json({ deleted: true });
});
