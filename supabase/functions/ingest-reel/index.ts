// POST /functions/v1/ingest-reel
// Body: { "url": string (link or share text), "note"?: string, "id"?: uuid }
// Plain logic:
//   1. Check the caller is signed in.
//   2. If the client sent an id we already have, return that row (idempotent retry).
//   3. Find the link, refuse any host that is not Instagram / TikTok / YouTube.
//   4. If the same video is already saved, return the saved row (no duplicates).
//   5. Ask oEmbed for author, caption and thumbnail (best effort, 4 s timeout).
//   6. Save the reel as "captured" and return it.
import { requireUser } from "../_shared/auth.ts";
import { HttpError, ok, readJsonObject, serveJson } from "../_shared/http.ts";
import { fetchOEmbed } from "../_shared/oembed.ts";
import { parseReelUrl, resolveShortLink } from "../_shared/reel_url.ts";
import { isUuid, optionalString, requireString } from "../_shared/validate.ts";

const DAILY_INGEST_LIMIT = 200;
const REEL_COLUMNS =
  "id,user_id,url,platform,external_id,author,caption,thumbnail_url,user_note,status,importance,intensity,area_id,quiz,created_at,updated_at";

type MetadataSource = "existing" | "oembed" | "note" | "none";

serveJson("ingest-reel", async (req) => {
  const { db } = await requireUser(req);
  const body = await readJsonObject(req);

  const rawUrl = requireString(body, "url", 4096);
  const note = optionalString(body, "note", 500);
  let clientId: string | null = null;
  if (body.id !== undefined && body.id !== null) {
    if (!isUuid(body.id)) throw new HttpError(400, "bad_request", "id must be a UUID.");
    clientId = body.id.toLowerCase();
  }

  // 2. Idempotent retry by client id.
  if (clientId) {
    const { data: existing, error } = await db.from("reels").select(REEL_COLUMNS).eq("id", clientId).maybeSingle();
    if (error) throw dbError("select-by-id", error);
    if (existing) return ok({ reel: existing, duplicate: true, metadata_source: "existing" as MetadataSource });
  }

  // 3. Parse and (for TikTok short links) resolve.
  let parsed = parseReelUrl(rawUrl);
  if (parsed.needsResolve) {
    const resolved = await resolveShortLink(parsed.url);
    if (resolved) parsed = resolved;
  }

  // 4. Same video already saved?
  if (parsed.externalId) {
    const { data: same, error } = await db
      .from("reels")
      .select(REEL_COLUMNS)
      .eq("platform", parsed.platform)
      .eq("external_id", parsed.externalId)
      .maybeSingle();
    if (error) throw dbError("select-dup", error);
    if (same) return ok({ reel: same, duplicate: true, metadata_source: "existing" as MetadataSource });
  }

  // Rate limit outbound oEmbed calls per user per day.
  const { data: allowed, error: quotaError } = await db.rpc("consume_daily_quota", {
    p_kind: "ingest_daily",
    p_limit: DAILY_INGEST_LIMIT,
  });
  if (quotaError) throw dbError("quota", quotaError);
  if (allowed !== true) throw new HttpError(429, "rate_limited", "That is a lot of reels for one day. Try again tomorrow.");

  // 5. Metadata.
  const meta = await fetchOEmbed(parsed.platform, parsed.url);
  const source: MetadataSource = meta && (meta.caption || meta.author) ? "oembed" : note ? "note" : "none";

  // 6. Insert. user_id defaults to auth.uid() in the database.
  const row: Record<string, unknown> = {
    url: parsed.url,
    platform: parsed.platform,
    external_id: parsed.externalId,
    author: meta?.author ?? null,
    caption: meta?.caption ?? null,
    thumbnail_url: meta?.thumbnailUrl ?? null,
    user_note: note,
    status: "captured",
  };
  if (clientId) row.id = clientId;

  const { data: inserted, error: insertError } = await db.from("reels").insert(row).select(REEL_COLUMNS).single();
  if (insertError) {
    if (insertError.code === "23505") {
      // Lost a race with a parallel share of the same video, or the id is taken.
      if (parsed.externalId) {
        const { data: same } = await db
          .from("reels")
          .select(REEL_COLUMNS)
          .eq("platform", parsed.platform)
          .eq("external_id", parsed.externalId)
          .maybeSingle();
        if (same) return ok({ reel: same, duplicate: true, metadata_source: "existing" as MetadataSource });
      }
      throw new HttpError(409, "conflict", "That id is already in use.");
    }
    throw dbError("insert", insertError);
  }
  return ok({ reel: inserted, duplicate: false, metadata_source: source }, 201);
});

function dbError(step: string, error: { code?: string; message?: string }): HttpError {
  console.error(`[ingest-reel] db ${step}`, error.code ?? "", error.message ?? "");
  return new HttpError(500, "internal", "Could not save the reel. Please try again.");
}
