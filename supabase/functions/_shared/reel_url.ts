// Reel URL handling: find the link, check the host against a fixed allow-list, work out the
// platform and video id, and build a clean canonical URL.
// SSRF rule (plain logic): the server only ever opens URLs whose host is EXACTLY one of the
// hosts below, over https, on the default port, with no username/password. Anything else is
// refused before any network call. Redirects are followed by hand, one hop at a time, and every
// hop is checked against the same list.
import { HttpError } from "./http.ts";

export type Platform = "instagram" | "tiktok" | "youtube";

const HOSTS: Record<string, Platform> = {
  "instagram.com": "instagram",
  "www.instagram.com": "instagram",
  "m.instagram.com": "instagram",
  "instagr.am": "instagram",
  "tiktok.com": "tiktok",
  "www.tiktok.com": "tiktok",
  "m.tiktok.com": "tiktok",
  "vm.tiktok.com": "tiktok",
  "vt.tiktok.com": "tiktok",
  "youtube.com": "youtube",
  "www.youtube.com": "youtube",
  "m.youtube.com": "youtube",
  "youtu.be": "youtube",
};

const IG_CODE = /^[A-Za-z0-9_-]{5,64}$/;
const TT_ID = /^\d{5,25}$/;
const TT_SHORT = /^[A-Za-z0-9]{4,32}$/;
const YT_ID = /^[A-Za-z0-9_-]{11}$/;

export interface ParsedReel {
  platform: Platform;
  /** Canonical https URL, safe to store and to pass to oEmbed. */
  url: string;
  /** Instagram shortcode, TikTok numeric id, or YouTube 11-char id. Null when a short link is unresolved. */
  externalId: string | null;
  /** True for TikTok short links (vm./vt./tiktok.com/t/...) that need one redirect lookup. */
  needsResolve: boolean;
}

/** Pulls the first http(s) link out of share-sheet text ("Look at this https://..."). */
export function extractFirstUrl(text: string): string | null {
  const match = /https?:\/\/[^\s<>"']+/i.exec(text);
  if (match) return match[0].replace(/[.,;:!?)\]}>]+$/, "");
  const bare = /(?:^|\s)((?:www\.|m\.|vm\.|vt\.)?(?:instagram\.com|instagr\.am|tiktok\.com|youtube\.com|youtu\.be)\/[^\s<>"']+)/i
    .exec(text);
  return bare ? "https://" + bare[1].replace(/[.,;:!?)\]}>]+$/, "") : null;
}

/** Returns the platform for an allowed host, or null. Exact match only. */
export function allowedPlatform(host: string): Platform | null {
  return HOSTS[host.toLowerCase()] ?? null;
}

function safeUrl(raw: string): URL {
  let u: URL;
  try {
    u = new URL(raw);
  } catch {
    throw new HttpError(400, "unsupported_url", "That does not look like a link.");
  }
  if (u.protocol === "http:") u.protocol = "https:";
  if (u.protocol !== "https:" || u.username || u.password || (u.port && u.port !== "443")) {
    throw new HttpError(422, "unsupported_url", "Only normal https links are supported.");
  }
  if (!allowedPlatform(u.hostname)) {
    throw new HttpError(422, "unsupported_host", "Quiblee reads Instagram, TikTok and YouTube links.");
  }
  return u;
}

export function parseReelUrl(input: string): ParsedReel {
  const found = extractFirstUrl(input);
  if (!found) throw new HttpError(400, "unsupported_url", "No link found in what was shared.");
  const u = safeUrl(found);
  const host = u.hostname.toLowerCase();
  const platform = allowedPlatform(host)!;
  const seg = u.pathname.split("/").filter(Boolean);
  const after = (markers: string[]): string | null => {
    const i = seg.findIndex((s) => markers.includes(s.toLowerCase()));
    return i >= 0 && i + 1 < seg.length ? seg[i + 1] : null;
  };

  if (platform === "instagram") {
    const code = after(["reel", "reels", "p", "tv"]);
    if (!code || !IG_CODE.test(code)) throw new HttpError(422, "unsupported_url", "That Instagram link is not a post or reel.");
    const kind = seg.some((s) => s.toLowerCase() === "p") ? "p" : "reel";
    return { platform, url: `https://www.instagram.com/${kind}/${code}/`, externalId: code, needsResolve: false };
  }

  if (platform === "tiktok") {
    const id = after(["video", "photo"]);
    if (id && TT_ID.test(id)) {
      const userSeg = seg.find((s) => s.startsWith("@"));
      const user = userSeg && /^@[A-Za-z0-9._]{1,40}$/.test(userSeg) ? userSeg : "@";
      const kind = seg.some((s) => s.toLowerCase() === "photo") ? "photo" : "video";
      return { platform, url: `https://www.tiktok.com/${user}/${kind}/${id}`, externalId: id, needsResolve: false };
    }
    const short = host === "vm.tiktok.com" || host === "vt.tiktok.com" ? seg[0] : after(["t"]);
    if (short && TT_SHORT.test(short)) {
      const base = host === "vm.tiktok.com" || host === "vt.tiktok.com" ? `https://${host}/${short}/` : `https://www.tiktok.com/t/${short}/`;
      return { platform, url: base, externalId: null, needsResolve: true };
    }
    throw new HttpError(422, "unsupported_url", "That TikTok link is not a video.");
  }

  // youtube
  let id: string | null = null;
  let isShort = false;
  if (host === "youtu.be") id = seg[0] ?? null;
  else {
    const fromPath = after(["shorts", "embed", "live"]);
    if (fromPath) {
      id = fromPath;
      isShort = seg[0]?.toLowerCase() === "shorts";
    } else id = u.searchParams.get("v");
  }
  if (!id || !YT_ID.test(id)) throw new HttpError(422, "unsupported_url", "That YouTube link is not a video.");
  const url = isShort ? `https://www.youtube.com/shorts/${id}` : `https://www.youtube.com/watch?v=${id}`;
  return { platform, url, externalId: id, needsResolve: false };
}

/**
 * Follows a TikTok short link by hand (redirect: "manual"), at most 3 hops, checking every
 * Location against the allow-list. Returns the parsed final URL, or null if it cannot resolve.
 */
export async function resolveShortLink(start: string, timeoutMs = 4000): Promise<ParsedReel | null> {
  let current = start;
  for (let hop = 0; hop < 3; hop++) {
    let res: Response;
    try {
      res = await fetch(current, {
        method: "GET",
        redirect: "manual",
        signal: AbortSignal.timeout(timeoutMs),
        headers: { "User-Agent": "QuibleeLinkResolver/1.0", "Accept": "text/html" },
      });
    } catch {
      return null;
    }
    await res.body?.cancel();
    const location = res.headers.get("location");
    if (res.status < 300 || res.status >= 400 || !location) return null;
    let next: URL;
    try {
      next = new URL(location, current);
    } catch {
      return null;
    }
    if (next.protocol !== "https:" || allowedPlatform(next.hostname) !== "tiktok") return null;
    try {
      const parsed = parseReelUrl(next.toString());
      if (!parsed.needsResolve) return parsed;
      current = parsed.url;
    } catch {
      return null;
    }
  }
  return null;
}
