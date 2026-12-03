// Reads the cafeteria menu from Instagram story screenshots (F-51), and
// translates manually typed dishes to English (F-53), with Gemini.
//
// POST, signed in (user JWT):
//   { "action": "read", "group_id": "...", "image_paths": ["<group_id>/....jpg", ...] }
//     (1 to 4 screenshots, read together in one call; "image_path" with a
//     single path is still accepted)
//     -> { "found": bool, "items": [{ category, name_tr, name_en, unsure }] }
//   { "action": "translate", "group_id": "...", "names": ["Mercimek çorbası"] }
//     -> { "names_en": ["Lentil soup"] }
//
// Every call first goes through start_menu_read (members only, 20 a day).
// Errors: { "error": code } with not_a_member, menu_read_limit,
// invalid_image_path, menu_images_too_large, menu_read_failed,
// menu_not_configured.
//
// Secrets: GEMINI_API_KEY; optional GEMINI_MODEL (default below).

import { createClient } from "npm:@supabase/supabase-js@2";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { geminiTokens, logUsage } from "../_shared/usage.ts";

const DEFAULT_MODEL = "gemini-3.5-flash-lite";
const CATEGORIES = ["soup", "main", "side", "dessert", "other"] as const;
const MAX_IMAGES = 4;
// Gemini takes about 20 MB of inline data per request; base64 adds a third.
const MAX_TOTAL_BYTES = 14 * 1024 * 1024;

type Item = {
  category: (typeof CATEGORIES)[number];
  name_tr: string;
  name_en: string;
  unsure: boolean;
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

class MenuError extends Error {
  constructor(readonly code: string, readonly status: number) {
    super(code);
  }
}

// ---------------------------------------------------------------------------
// Gemini
// ---------------------------------------------------------------------------
async function gemini(
  parts: unknown[],
  schema: Record<string, unknown>,
  usage: { operation: "menu_read" | "menu_translate"; groupId: string },
): Promise<unknown> {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) throw new MenuError("menu_not_configured", 503);
  const model = Deno.env.get("GEMINI_MODEL") || DEFAULT_MODEL;

  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify({
        contents: [{ role: "user", parts }],
        generationConfig: {
          responseMimeType: "application/json",
          responseJsonSchema: schema,
          thinkingConfig: { thinkingLevel: "LOW" },
        },
      }),
    },
  );
  if (!res.ok) {
    console.error(`gemini ${res.status}: ${await res.text()}`);
    await logUsage({ provider: "gemini", ...usage, ok: false });
    throw new MenuError("menu_read_failed", 502);
  }

  const body = await res.json();
  await logUsage({ provider: "gemini", ...usage, ...geminiTokens(body) });
  const candidate = body.candidates?.[0];
  if (!candidate || candidate.finishReason !== "STOP") {
    console.error(
      "gemini stopped:",
      body.promptFeedback?.blockReason ?? candidate?.finishReason,
    );
    throw new MenuError("menu_read_failed", 502);
  }
  const text = (candidate.content?.parts ?? [])
    .map((p: { text?: string; thought?: boolean }) => (p.thought ? "" : p.text ?? ""))
    .join("");
  try {
    return JSON.parse(text);
  } catch {
    console.error("gemini returned non-JSON:", text.slice(0, 500));
    throw new MenuError("menu_read_failed", 502);
  }
}

function readPrompt(count: number): string {
  const intro = count === 1
    ? "This is a screenshot of a Turkish workplace cafeteria's Instagram story showing today's lunch menu."
    : `These ${count} screenshots are Instagram stories of a Turkish workplace cafeteria. Together they show today's lunch menu (for example main courses in one, sides and desserts in another).

List each dish once, even if it appears in more than one screenshot. Go through the screenshots in order.`;
  return `${intro}

${READ_RULES}`;
}

const READ_RULES = `List every dish on the menu, in the order shown. For each one:
- category: soup, main, side, dessert or other (drinks, salads, bread and anything else)
- name_tr: the dish name in Turkish as written, with normal Turkish capitalization ("Ezogelin çorbası", not "EZOGELİN ÇORBASI") and spelling mistakes fixed
- name_en: a short, natural English name; for Turkish dishes without a common English name keep the Turkish name and explain briefly, e.g. "Cacık (yogurt with cucumber)"
- unsure: true if the text is hard to read and you had to guess

Leave out prices, calories, dates, the cafeteria's name, hashtags and decoration.
If no image shows a food menu, set found to false and return no items. Ignore images that are not part of the menu.`;

const READ_SCHEMA = {
  type: "object",
  properties: {
    found: { type: "boolean" },
    items: {
      type: "array",
      items: {
        type: "object",
        properties: {
          category: { type: "string", enum: [...CATEGORIES] },
          name_tr: { type: "string" },
          name_en: { type: "string" },
          unsure: { type: "boolean" },
        },
        required: ["category", "name_tr", "name_en", "unsure"],
      },
    },
  },
  required: ["found", "items"],
};

const TRANSLATE_SCHEMA = {
  type: "object",
  properties: { names_en: { type: "array", items: { type: "string" } } },
  required: ["names_en"],
};

function cleanItems(raw: unknown): { found: boolean; items: Item[] } {
  const r = raw as { found?: unknown; items?: unknown };
  const items = (Array.isArray(r.items) ? r.items : [])
    .map((i: Record<string, unknown>) => ({
      category: CATEGORIES.includes(i.category as Item["category"])
        ? (i.category as Item["category"])
        : "other",
      name_tr: String(i.name_tr ?? "").trim().slice(0, 120),
      name_en: String(i.name_en ?? "").trim().slice(0, 120),
      unsure: i.unsure === true,
    }))
    .filter((i) => i.name_tr.length > 0)
    .slice(0, 40);
  return { found: r.found === true && items.length > 0, items };
}

// ---------------------------------------------------------------------------
Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
  );

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  const groupId = String(body.group_id ?? "");

  try {
    // Membership and the daily limit, as the signed-in user.
    const { error: quotaError } = await supabase.rpc("start_menu_read", {
      p_group_id: groupId,
    });
    if (quotaError) {
      const code = ["not_a_member", "menu_read_limit", "not_authenticated"]
          .find((c) => quotaError.message.includes(c)) ?? "menu_read_failed";
      return json({ error: code }, code === "menu_read_limit" ? 429 : 403);
    }

    if (body.action === "read") {
      const paths = (Array.isArray(body.image_paths)
        ? body.image_paths
        : body.image_path != null ? [body.image_path] : [])
        .map((p) => String(p ?? ""));
      if (
        paths.length === 0 || paths.length > MAX_IMAGES ||
        paths.some((p) => !p.startsWith(`${groupId}/`) || p.includes(".."))
      ) {
        return json({ error: "invalid_image_path" }, 400);
      }

      const files = await Promise.all(paths.map(async (path) => {
        const { data: file, error } = await supabase.storage
          .from("menu-images")
          .download(path);
        if (error || !file) return null;
        const mimeType = file.type && file.type.startsWith("image/")
          ? file.type
          : path.endsWith(".png") ? "image/png" : "image/jpeg";
        return { mimeType, bytes: new Uint8Array(await file.arrayBuffer()) };
      }));
      if (files.some((f) => f === null)) {
        return json({ error: "invalid_image_path" }, 400);
      }
      const images = files as { mimeType: string; bytes: Uint8Array }[];
      const total = images.reduce((n, f) => n + f.bytes.length, 0);
      if (total > MAX_TOTAL_BYTES) {
        return json({ error: "menu_images_too_large" }, 413);
      }

      const raw = await gemini(
        [
          ...images.map((f) => ({
            inlineData: { mimeType: f.mimeType, data: encodeBase64(f.bytes) },
          })),
          { text: readPrompt(images.length) },
        ],
        READ_SCHEMA,
        { operation: "menu_read", groupId },
      );
      return json(cleanItems(raw));
    }

    if (body.action === "translate") {
      const names = (Array.isArray(body.names) ? body.names : [])
        .map((n) => String(n).trim().slice(0, 120))
        .slice(0, 30);
      if (names.length === 0) return json({ names_en: [] });
      const raw = await gemini(
        [{
          text: "Translate these Turkish cafeteria dish names to short, natural " +
            "English, in the same order. For Turkish dishes without a common " +
            'English name keep the Turkish name and explain briefly, e.g. "Cacık ' +
            '(yogurt with cucumber)".\n\n' + JSON.stringify(names),
        }],
        TRANSLATE_SCHEMA,
        { operation: "menu_translate", groupId },
      ) as { names_en?: unknown };
      const out = Array.isArray(raw.names_en) ? raw.names_en : [];
      return json({
        names_en: names.map((_, i) => String(out[i] ?? "").trim().slice(0, 120)),
      });
    }

    return json({ error: "bad_request" }, 400);
  } catch (e) {
    if (e instanceof MenuError) return json({ error: e.code }, e.status);
    console.error(e);
    return json({ error: "menu_read_failed" }, 500);
  }
});
