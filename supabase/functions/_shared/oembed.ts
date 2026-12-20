// oEmbed metadata. Plain logic:
//   TikTok and YouTube: public oEmbed endpoints, no key. Best effort: if they fail, we still save the reel.
//   Instagram: Meta's oEmbed endpoint, only when META_OEMBED_TOKEN is set. Otherwise we rely on
//   the person's own note.
// The endpoint hosts are fixed constants; the reel URL is only ever passed as a query parameter.
import type { Platform } from "./reel_url.ts";
import { clip } from "./validate.ts";

export interface ReelMetadata {
  author: string | null;
  caption: string | null;
  thumbnailUrl: string | null;
}

const MAX_BYTES = 256 * 1024;

function endpointFor(platform: Platform, url: string): string | null {
  const q = encodeURIComponent(url);
  switch (platform) {
    case "tiktok":
      return `https://www.tiktok.com/oembed?url=${q}`;
    case "youtube":
      return `https://www.youtube.com/oembed?url=${q}&format=json`;
    case "instagram": {
      const token = Deno.env.get("META_OEMBED_TOKEN");
      if (!token) return null;
      const version = /^v\d{1,3}\.\d$/.test(Deno.env.get("META_GRAPH_VERSION") ?? "")
        ? Deno.env.get("META_GRAPH_VERSION")!
        : "v25.0";
      return `https://graph.facebook.com/${version}/instagram_oembed?url=${q}&omitscript=true&access_token=${encodeURIComponent(token)}`;
    }
  }
}

function safeThumb(value: unknown): string | null {
  const s = clip(value, 2048);
  if (!s) return null;
  try {
    const u = new URL(s);
    return u.protocol === "https:" && !u.username && !u.password ? u.toString() : null;
  } catch {
    return null;
  }
}

/** Returns metadata or null. Never throws; failures are logged without the token. */
export async function fetchOEmbed(platform: Platform, url: string, timeoutMs = 4000): Promise<ReelMetadata | null> {
  const endpoint = endpointFor(platform, url);
  if (!endpoint) return null;
  try {
    const res = await fetch(endpoint, {
      redirect: "error",
      signal: AbortSignal.timeout(timeoutMs),
      headers: { "Accept": "application/json", "User-Agent": "QuibleeOEmbed/1.0" },
    });
    if (!res.ok) {
      await res.body?.cancel();
      console.warn(`[oembed] ${platform} status ${res.status}`);
      return null;
    }
    const buf = await res.arrayBuffer();
    if (buf.byteLength > MAX_BYTES) return null;
    // YouTube has been reported to send JSON with a text/html content type, so parse regardless.
    const data = JSON.parse(new TextDecoder().decode(buf)) as Record<string, unknown>;
    return {
      author: clip(data.author_name, 200),
      caption: clip(data.title, 2200),
      thumbnailUrl: safeThumb(data.thumbnail_url),
    };
  } catch (err) {
    console.warn(`[oembed] ${platform} failed: ${err instanceof Error ? err.name : "error"}`);
    return null;
  }
}
