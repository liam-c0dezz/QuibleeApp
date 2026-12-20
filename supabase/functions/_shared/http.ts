// Shared HTTP helpers: CORS, the { ok, data, error } envelope, and JSON body reading.
// Plain logic: every response has the same shape. If ok is true, data holds the result.
// If ok is false, error holds a stable machine code and a short human message. Internal
// details (stack traces, SQL text, upstream bodies) are logged, never returned.

export const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
};

export type ErrorCode =
  | "bad_request"
  | "unauthorized"
  | "forbidden"
  | "not_found"
  | "method_not_allowed"
  | "payload_too_large"
  | "unsupported_host"
  | "unsupported_url"
  | "conflict"
  | "rate_limited"
  | "plan_locked"
  | "verification_failed"
  | "upstream_failed"
  | "not_configured"
  | "internal";

export class HttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: ErrorCode,
    message: string,
    readonly data: unknown = null,
  ) {
    super(message);
  }
}

export function ok<T>(data: T, status = 200): Response {
  return new Response(JSON.stringify({ ok: true, data, error: null }), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

export function fail(status: number, code: ErrorCode, message: string, data: unknown = null): Response {
  return new Response(JSON.stringify({ ok: false, data, error: { code, message } }), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

const MAX_BODY_BYTES = 64 * 1024;

/** Reads a JSON object body with a size cap. Throws HttpError on anything else. */
export async function readJsonObject(req: Request, maxBytes = MAX_BODY_BYTES): Promise<Record<string, unknown>> {
  const declared = Number(req.headers.get("content-length") ?? "0");
  if (declared > maxBytes) throw new HttpError(413, "payload_too_large", "Request body is too large.");
  const text = await req.text();
  if (new TextEncoder().encode(text).byteLength > maxBytes) {
    throw new HttpError(413, "payload_too_large", "Request body is too large.");
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(text);
  } catch {
    throw new HttpError(400, "bad_request", "Body must be valid JSON.");
  }
  if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new HttpError(400, "bad_request", "Body must be a JSON object.");
  }
  return parsed as Record<string, unknown>;
}

/**
 * Wraps a handler: answers CORS preflight, allows POST only, converts thrown errors
 * into the envelope. Unknown errors become a generic 500 and are logged server-side.
 */
export function serveJson(name: string, handler: (req: Request) => Promise<Response>): void {
  Deno.serve(async (req: Request) => {
    if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
    if (req.method !== "POST") return fail(405, "method_not_allowed", "Use POST.");
    try {
      return await handler(req);
    } catch (err) {
      if (err instanceof HttpError) return fail(err.status, err.code, err.message, err.data);
      console.error(`[${name}] unhandled`, err instanceof Error ? err.message : String(err));
      return fail(500, "internal", "Something went wrong. Please try again.");
    }
  });
}
