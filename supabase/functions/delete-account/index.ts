// POST /functions/v1/delete-account
// Body: none. Anything sent is ignored and never read.
// Plain logic:
//   1. Signed in? The caller's own token is the only thing that decides who is deleted.
//   2. Delete that auth user with the service role. Every table references auth.users with
//      ON DELETE CASCADE, so all of the person's rows are removed in the same step.
//   3. Answer { deleted: true }. The app then forgets its saved session.
// This does not cancel an App Store subscription; only the person can do that with Apple.
import { deleteAccount } from "../_shared/account.ts";
import { requireUser, serviceClient } from "../_shared/auth.ts";
import { ok, serveJson } from "../_shared/http.ts";

serveJson("delete-account", async (req) => {
  const { user } = await requireUser(req);
  return ok(await deleteAccount(user.id, serviceClient().auth.admin));
});
