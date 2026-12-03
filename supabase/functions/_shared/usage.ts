// Records paid external API calls in private.api_usage (through the
// service-role RPC log_api_usage), for the daily report.
//
// Logging never fails the caller's request: errors are only printed.

import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

export type Usage = {
  provider: "gemini" | "google_places" | "google_routes" | "google_geocode";
  operation: string;
  units?: number;
  inputTokens?: number | null;
  outputTokens?: number | null;
  ok?: boolean;
  groupId?: string | null;
};

let admin: SupabaseClient | null = null;

function client(): SupabaseClient | null {
  if (admin) return admin;
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return null;
  admin = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return admin;
}

export async function logUsage(u: Usage): Promise<void> {
  const db = client();
  if (!db) return;
  try {
    const { error } = await db.rpc("log_api_usage", {
      p_provider: u.provider,
      p_operation: u.operation,
      p_units: u.units ?? 1,
      p_input_tokens: u.inputTokens ?? null,
      p_output_tokens: u.outputTokens ?? null,
      p_ok: u.ok ?? true,
      p_group_id: u.groupId ?? null,
    });
    if (error) console.error("log_api_usage:", error.message);
  } catch (e) {
    console.error("log_api_usage:", e instanceof Error ? e.message : String(e));
  }
}

/// Gemini's usageMetadata → input and output tokens (thinking is billed as
/// output).
export function geminiTokens(
  // deno-lint-ignore no-explicit-any
  body: any,
): { inputTokens: number | null; outputTokens: number | null } {
  const m = body?.usageMetadata;
  if (!m) return { inputTokens: null, outputTokens: null };
  return {
    inputTokens: m.promptTokenCount ?? null,
    outputTokens: (m.candidatesTokenCount ?? 0) + (m.thoughtsTokenCount ?? 0),
  };
}
