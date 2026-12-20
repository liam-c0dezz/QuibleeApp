// POST /functions/v1/sync-entitlement
// Body: { "signed_transaction": string }  (StoreKit 2 Transaction.jwsRepresentation)
// Plain logic:
//   1. Signed in? Verify the JWS against Apple's pinned root (see _shared/storekit.ts).
//   2. It must be for our bundle id, one of our product ids, and an allowed environment.
//   3. If the purchase carries an appAccountToken, it must be this user's id.
//   4. One original transaction belongs to one Quiblee user. Someone else's -> 409.
//   5. The tier comes from the verified product id (starter or unlimited, see
//      _shared/allowance.ts). Active = not revoked and expiry in the future; otherwise "free".
//      Write `entitlements` with the service role. A different purchase that is still active
//      is never replaced by one that is ended or lower.
import { keepCurrentEntitlement, tierForProduct } from "../_shared/allowance.ts";
import { requireUser, serviceClient } from "../_shared/auth.ts";
import { HttpError, ok, readJsonObject, serveJson } from "../_shared/http.ts";
import { StoreKitVerificationError, verifyStoreKitJWS } from "../_shared/storekit.ts";
import { requireString } from "../_shared/validate.ts";

const ENT_COLUMNS = "user_id,tier,product_id,expires_at,original_transaction_id,environment,updated_at";

serveJson("sync-entitlement", async (req) => {
  const { user } = await requireUser(req);
  const body = await readJsonObject(req, 32 * 1024);
  const jws = requireString(body, "signed_transaction", 16 * 1024);

  const pin = Deno.env.get("APPLE_ROOT_CA_G3_SHA256");
  const bundleId = Deno.env.get("APPLE_BUNDLE_ID");
  if (!pin || !bundleId) throw new HttpError(503, "not_configured", "Purchases are not set up on the server yet.");
  const allowedEnvs = new Set(
    (Deno.env.get("APPLE_ALLOWED_ENVIRONMENTS") ?? "Production,Sandbox").split(",").map((s) => s.trim()).filter(Boolean),
  );

  // 1. Verify.
  let tx;
  try {
    tx = await verifyStoreKitJWS(jws, pin);
  } catch (err) {
    const reason = err instanceof StoreKitVerificationError ? err.message : "unexpected";
    console.warn(`[sync-entitlement] verification failed: ${reason}`);
    throw new HttpError(400, "verification_failed", "That purchase could not be verified.");
  }

  // 2. Ours?
  if (tx.bundleId !== bundleId) throw new HttpError(400, "verification_failed", "That purchase is for a different app.");
  const productTier = tierForProduct(tx.productId);
  if (!productTier) throw new HttpError(400, "verification_failed", "Unknown product.");
  if (tx.environment && !allowedEnvs.has(tx.environment)) {
    throw new HttpError(400, "verification_failed", "Purchase environment not accepted.");
  }

  // 3. Bound to this user?
  const requireToken = Deno.env.get("APPLE_REQUIRE_APP_ACCOUNT_TOKEN") === "true";
  if (tx.appAccountToken) {
    if (tx.appAccountToken.toLowerCase() !== user.id.toLowerCase()) {
      throw new HttpError(403, "forbidden", "That purchase belongs to a different account.");
    }
  } else if (requireToken) {
    throw new HttpError(400, "verification_failed", "Purchase is not linked to an account.");
  }

  const admin = serviceClient();

  // 4. One original transaction, one user.
  const { data: owner, error: ownerError } = await admin
    .from("entitlements")
    .select("user_id")
    .eq("original_transaction_id", tx.originalTransactionId)
    .maybeSingle();
  if (ownerError) throw dbError("owner", ownerError);
  if (owner && owner.user_id !== user.id) {
    throw new HttpError(409, "conflict", "This purchase is already linked to another Quiblee account.");
  }

  // 5. Tier and expiry.
  const now = new Date();
  const revoked = typeof tx.revocationDate === "number";
  const expiresMs = typeof tx.expiresDate === "number" ? tx.expiresDate : null;
  if (expiresMs === null) throw new HttpError(400, "verification_failed", "Subscription has no expiry date.");
  const active = !revoked && expiresMs > now.getTime();
  const tier = active ? productTier : "free";

  const { data: current, error: currentError } = await admin.from("entitlements").select(ENT_COLUMNS).eq("user_id", user.id)
    .maybeSingle();
  if (currentError) throw dbError("current", currentError);

  if (keepCurrentEntitlement(current ?? null, { tier, originalTransactionId: tx.originalTransactionId }, now)) {
    return ok({ entitlement: current, applied: false, verification: verificationNote() });
  }

  const row = {
    user_id: user.id,
    tier,
    product_id: tx.productId,
    expires_at: new Date(expiresMs).toISOString(),
    original_transaction_id: tx.originalTransactionId,
    environment: tx.environment ?? null,
  };
  const { data: saved, error: saveError } = await admin
    .from("entitlements")
    .upsert(row, { onConflict: "user_id" })
    .select(ENT_COLUMNS)
    .single();
  if (saveError) {
    if (saveError.code === "23505") throw new HttpError(409, "conflict", "This purchase is already linked to another Quiblee account.");
    throw dbError("upsert", saveError);
  }
  return ok({ entitlement: saved, applied: true, verification: verificationNote() });
});

function verificationNote() {
  return { chain: true, signature: true, root_pinned: true, revocation_checked: false };
}

function dbError(step: string, error: { code?: string; message?: string }): HttpError {
  console.error(`[sync-entitlement] db ${step}`, error.code ?? "", error.message ?? "");
  return new HttpError(500, "internal", "Could not save the purchase. Please try again.");
}
