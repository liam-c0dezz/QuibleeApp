// Small, dependency-free validators for request bodies.
import { HttpError } from "./http.ts";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isUuid(value: unknown): value is string {
  return typeof value === "string" && UUID_RE.test(value);
}

export function requireUuid(body: Record<string, unknown>, key: string): string {
  const value = body[key];
  if (!isUuid(value)) throw new HttpError(400, "bad_request", `${key} must be a UUID.`);
  return value.toLowerCase();
}

/** Required string, trimmed, length-checked, control characters removed. */
export function requireString(body: Record<string, unknown>, key: string, max: number): string {
  const value = optionalString(body, key, max);
  if (value === null) throw new HttpError(400, "bad_request", `${key} is required.`);
  return value;
}

/** Optional string: returns null when missing or blank. */
export function optionalString(body: Record<string, unknown>, key: string, max: number): string | null {
  const value = body[key];
  if (value === undefined || value === null) return null;
  if (typeof value !== "string") throw new HttpError(400, "bad_request", `${key} must be a string.`);
  const cleaned = cleanText(value);
  if (cleaned.length === 0) return null;
  if (cleaned.length > max) throw new HttpError(400, "bad_request", `${key} is longer than ${max} characters.`);
  return cleaned;
}

/** Removes ASCII control characters (keeps newline and tab) and trims. */
export function cleanText(value: string): string {
  // deno-lint-ignore no-control-regex
  return value.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, "").trim();
}

/** Clamp and truncate untrusted upstream text (oEmbed, model output). */
export function clip(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const cleaned = cleanText(value);
  if (!cleaned) return null;
  return cleaned.length > max ? cleaned.slice(0, max - 1).trimEnd() + "…" : cleaned;
}

export function requireInt(value: unknown, key: string, min: number, max: number): number {
  if (typeof value !== "number" || !Number.isInteger(value) || value < min || value > max) {
    throw new HttpError(400, "bad_request", `${key} must be an integer from ${min} to ${max}.`);
  }
  return value;
}
