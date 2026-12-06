// Supabase Edge Function: estimate-food
//
// Takes a photo of a food (plus an optional description, e.g. "Schokocroissant
// vom Bäcker") and asks Claude for an estimate of the weight, calories and
// macros, each with a range. The app shows the estimate for review; nothing is
// logged or saved without the user confirming it.
//
// Secrets (Supabase Dashboard -> Edge Functions -> Secrets):
//   ANTHROPIC_API_KEY  required. Never put this key into the app.
//   ANTHROPIC_MODEL    optional, defaults to DEFAULT_MODEL below.
//
// The app calls this function with the project's publishable (or legacy anon)
// key in the `apikey` header. Because a publishable key is not a JWT, JWT
// verification must be OFF for this function; the key check below replaces
// it. See docs/foto-schaetzung-einrichten.md.

import Anthropic from "npm:@anthropic-ai/sdk";

const DEFAULT_MODEL = "claude-opus-5-5";

/// Base64 of a ~3 MB image. The app sends a 1024 px WebP of 100-300 KB, so
/// this only stops misuse.
const MAX_IMAGE_BASE64_CHARS = 4_200_000;
const MAX_DESCRIPTION_CHARS = 500;
const MEDIA_TYPES = ["image/jpeg", "image/png", "image/webp", "image/gif"];

const range = {
  type: "object",
  properties: {
    low: { type: "number" },
    estimate: { type: "number" },
    high: { type: "number" },
  },
  required: ["low", "estimate", "high"],
  additionalProperties: false,
};

const estimateSchema = {
  type: "object",
  properties: {
    is_food: {
      type: "boolean",
      description: "false if the photo and text show no food or drink",
    },
    name: {
      type: "string",
      description: "Short food name in the user's language",
    },
    weight_g: range,
    energy_kcal: range,
    protein_g: range,
    carbs_g: range,
    fat_g: range,
    confidence: { type: "string", enum: ["low", "medium", "high"] },
    reasoning: {
      type: "string",
      description:
        "One or two short sentences in the user's language on how the weight and values were estimated",
    },
  },
  required: [
    "is_food",
    "name",
    "weight_g",
    "energy_kcal",
    "protein_g",
    "carbs_g",
    "fat_g",
    "confidence",
    "reasoning",
  ],
  additionalProperties: false,
};

const SYSTEM_PROMPT =
  `You estimate the nutrition of a single food item or a single portion from a photo and an optional description, for a personal food diary.

Rules:
- Estimate for exactly what is shown (or described) as one portion, e.g. one chocolate croissant, one slice of cake, one plate.
- The description is from the user and wins over what you see: brand, bakery, size, filling, "half eaten", a stated weight.
- First estimate the weight in grams, using the plate, cutlery, hands, packaging or typical sizes as scale. Then derive energy and macros for that weight from typical reference values (e.g. BLS, USDA) for this kind of food.
- All numbers are for the whole portion, not per 100 g.
- Give a realistic range: low <= estimate <= high. Make the range wider when the size, filling or recipe is uncertain.
- Energy should roughly match 4 kcal/g protein + 4 kcal/g carbs + 9 kcal/g fat.
- name and reasoning are written in the user's app language.
- If the input shows no food or drink, set is_food to false and all numbers to 0.`;

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/// The keys a caller may present: every publishable key of this project, plus
/// the legacy anon key while it exists.
function allowedKeys(): Set<string> {
  const keys = new Set<string>();
  const publishable = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (publishable) {
    try {
      const parsed = JSON.parse(publishable);
      for (const value of Object.values(parsed)) {
        if (typeof value === "string" && value) keys.add(value);
      }
    } catch (_) {
      // Ignore a malformed value; the anon key may still be there.
    }
  }
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (anon) keys.add(anon);
  return keys;
}

function callerKey(req: Request): string | null {
  const apikey = req.headers.get("apikey");
  if (apikey) return apikey.trim();
  const auth = req.headers.get("authorization");
  if (auth?.toLowerCase().startsWith("bearer ")) return auth.slice(7).trim();
  return null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json(405, { error: "method_not_allowed" });
  }

  const key = callerKey(req);
  if (!key || !allowedKeys().has(key)) {
    return json(401, { error: "unauthorized" });
  }

  const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
  if (!apiKey) {
    return json(500, { error: "missing_anthropic_key" });
  }

  let body: {
    image_base64?: unknown;
    media_type?: unknown;
    description?: unknown;
    language?: unknown;
  };
  try {
    body = await req.json();
  } catch (_) {
    return json(400, { error: "invalid_json" });
  }

  const image = typeof body.image_base64 === "string" ? body.image_base64 : "";
  const mediaType = typeof body.media_type === "string" ? body.media_type : "";
  const description = typeof body.description === "string"
    ? body.description.trim().slice(0, MAX_DESCRIPTION_CHARS)
    : "";
  const language = typeof body.language === "string" &&
      /^[a-z]{2,3}$/.test(body.language)
    ? body.language
    : "de";

  if (!image && !description) {
    return json(400, { error: "empty_request" });
  }
  if (image) {
    if (image.length > MAX_IMAGE_BASE64_CHARS) {
      return json(413, { error: "image_too_large" });
    }
    if (!MEDIA_TYPES.includes(mediaType)) {
      return json(400, { error: "unsupported_media_type" });
    }
  }

  const content: Anthropic.Messages.ContentBlockParam[] = [];
  if (image) {
    content.push({
      type: "image",
      source: {
        type: "base64",
        media_type: mediaType as "image/jpeg",
        data: image,
      },
    });
  }
  content.push({
    type: "text",
    text: `App language: "${language}".\n` +
      (description
        ? `User's description:\n<description>\n${description}\n</description>`
        : "The user gave no description."),
  });

  const client = new Anthropic({ apiKey });
  try {
    const response = await client.beta.messages.create({
      model: Deno.env.get("ANTHROPIC_MODEL") || DEFAULT_MODEL,
      max_tokens: 16000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      system: SYSTEM_PROMPT,
      messages: [{ role: "user", content }],
      output_config: {
        effort: "medium",
        format: { type: "json_schema", schema: estimateSchema },
      },
      // deno-lint-ignore no-explicit-any
    } as any);

    if (response.stop_reason === "refusal") {
      return json(422, { error: "refused" });
    }
    let text = "";
    for (const block of response.content) {
      if (block.type === "text") text += block.text;
    }
    let estimate: unknown;
    try {
      estimate = JSON.parse(text);
    } catch (_) {
      return json(502, { error: "unreadable_answer" });
    }
    return json(200, { estimate, model: response.model });
  } catch (error) {
    if (error instanceof Anthropic.APIError) {
      // Log the status only: the error can echo parts of the request.
      console.error(`Anthropic API error ${error.status}`);
      if (error.status === 400) {
        // A rejected request names the parameter, not the photo or text.
        console.error(error.message);
      }
      const status = error.status === 401 || error.status === 403
        ? "anthropic_auth"
        : error.status === 429
        ? "rate_limited"
        : error.status === 400 && /credit/i.test(error.message)
        ? "anthropic_billing"
        : "anthropic_error";
      return json(502, { error: status });
    }
    console.error("Unexpected error", (error as Error)?.name);
    return json(500, { error: "internal" });
  }
});
