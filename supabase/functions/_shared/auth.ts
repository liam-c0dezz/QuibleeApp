// Auth helper. Plain logic: if the request has no valid Supabase user token, stop with 401.
// If it does, return the user and a Supabase client that acts AS that user, so every
// database call is checked by Row Level Security.
import { createClient, type SupabaseClient, type User } from "jsr:@supabase/supabase-js@2";
import { HttpError } from "./http.ts";

function requireEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new HttpError(500, "not_configured", "Server is not configured.");
  return value;
}

export interface AuthContext {
  user: User;
  /** Client scoped to the caller's JWT. RLS applies. */
  db: SupabaseClient;
}

export async function requireUser(req: Request): Promise<AuthContext> {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+([A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+)$/.exec(header.trim());
  if (!match) throw new HttpError(401, "unauthorized", "Sign in first.");
  const token = match[1];

  const db = createClient(requireEnv("SUPABASE_URL"), requireEnv("SUPABASE_ANON_KEY"), {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });

  // getUser(token) asks Supabase Auth to validate the token (signature, expiry, revocation).
  const { data, error } = await db.auth.getUser(token);
  if (error || !data?.user) throw new HttpError(401, "unauthorized", "Your session has expired. Sign in again.");
  return { user: data.user, db };
}

/** Service-role client. Bypasses RLS: use only for writes the user may not do (entitlements). */
export function serviceClient(): SupabaseClient {
  return createClient(requireEnv("SUPABASE_URL"), requireEnv("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}
