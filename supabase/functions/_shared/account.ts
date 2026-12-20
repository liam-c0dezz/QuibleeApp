// Account deletion. Plain logic: remove one auth user with the admin API. Every table row
// that belongs to that user references auth.users with ON DELETE CASCADE, so the reels,
// plans, steps, habit logs, areas, profile, entitlement and usage counters go with it.
import { HttpError } from "./http.ts";

/** The one admin call this needs. `serviceClient().auth.admin` fits this shape. */
export interface UserAdmin {
  deleteUser(id: string): Promise<{ error: { status?: number; message?: string } | null }>;
}

export interface DeletedAccount {
  deleted: true;
}

const USER_GONE_STATUS = 404;

/**
 * Deletes the given user. `userId` must come from the caller's verified token, never from
 * the request body. A user that is already gone counts as deleted, so a retry after a lost
 * answer still succeeds. Any other failure becomes a 500 with no internal detail.
 */
export async function deleteAccount(userId: string, admin: UserAdmin): Promise<DeletedAccount> {
  let error: { status?: number; message?: string } | null;
  try {
    ({ error } = await admin.deleteUser(userId));
  } catch (err) {
    error = { message: err instanceof Error ? err.message : String(err) };
  }
  if (error && error.status !== USER_GONE_STATUS) {
    console.error("[delete-account] admin delete failed", error.status ?? "", error.message ?? "");
    throw new HttpError(500, "internal", "Could not delete your data. Nothing was removed. Please try again.");
  }
  return { deleted: true };
}
