// Passes and the monthly plan allowance. Pure logic, no I/O, so it is unit tested.
// The app's QuibleeCore `PlanAllowance` and `ProductCatalog`, and the database trigger in
// migrations/0002_passes.sql, apply the same rule. Change all of them together.
//
// Plain logic:
//   1. Saving reels is free for everyone. Writing a plan needs an active paid pass.
//   2. A pass is active while its tier is paid and expires_at is in the future. A paid row with
//      no expiry is NOT active: every product is a subscription, so a missing date is an error.
//   3. Starter writes 10 plans per UTC calendar month. Unlimited has no cap.
//   4. A refusal carries a reason: "no_pass" (free or ended) or "monthly_limit" (Starter, used up).
//
// Intended App Store prices (set in App Store Connect, never in code): Starter $3.99/month or
// $29.99/year; Unlimited $7.99/month or $39.99/year with a 7-day free trial on the yearly.

export type Tier = "free" | "starter" | "unlimited";
export type LockReason = "no_pass" | "monthly_limit";

export const STARTER_MONTHLY_PLANS = 10;

export const PRODUCT_TIERS: Readonly<Record<string, Exclude<Tier, "free">>> = Object.freeze({
  quiblee_starter_monthly: "starter",
  quiblee_starter_yearly: "starter",
  quiblee_unlimited_monthly: "unlimited",
  quiblee_unlimited_yearly: "unlimited",
});

const TIER_RANK: Readonly<Record<Tier, number>> = { free: 0, starter: 1, unlimited: 2 };

export interface EntitlementRow {
  tier: string;
  expires_at: string | null;
  original_transaction_id?: string | null;
}

export type AllowanceDecision =
  | { allowed: true; tier: Tier; used: number; limit: number | null; remaining: number | null }
  | { allowed: false; reason: LockReason; tier: Tier; used: number; limit: number; remaining: 0 };

/** The tier a product unlocks, or null for a product that is not ours. */
export function tierForProduct(productId: string): Exclude<Tier, "free"> | null {
  return Object.hasOwn(PRODUCT_TIERS, productId) ? PRODUCT_TIERS[productId] : null;
}

/** Plans per calendar month; null means no cap. */
export function monthlyLimit(tier: Tier): number | null {
  if (tier === "unlimited") return null;
  return tier === "starter" ? STARTER_MONTHLY_PLANS : 0;
}

function asTier(value: string): Tier {
  return value === "starter" || value === "unlimited" ? value : "free";
}

/** The tier that applies at `now`: the paid tier while active, otherwise free. */
export function effectiveTier(row: EntitlementRow | null, now: Date): Tier {
  if (!row) return "free";
  const tier = asTier(row.tier);
  if (tier === "free" || row.expires_at === null) return "free";
  const expires = Date.parse(row.expires_at);
  return Number.isFinite(expires) && expires > now.getTime() ? tier : "free";
}

export function decidePlanAllowance(
  input: { entitlement: EntitlementRow | null; plansThisMonth: number; now: Date },
): AllowanceDecision {
  const tier = effectiveTier(input.entitlement, input.now);
  const used = Number.isFinite(input.plansThisMonth) ? Math.max(0, Math.floor(input.plansThisMonth)) : 0;
  const limit = monthlyLimit(tier);
  if (limit === null) return { allowed: true, tier, used, limit: null, remaining: null };
  if (tier === "free") return { allowed: false, reason: "no_pass", tier, used, limit, remaining: 0 };
  const remaining = Math.max(0, limit - used);
  if (remaining === 0) return { allowed: false, reason: "monthly_limit", tier, used, limit, remaining: 0 };
  return { allowed: true, tier, used, limit, remaining };
}

/** First day of the UTC month of `now`, as "YYYY-MM-01" (the usage counter's period_start). */
export function utcMonthStart(now: Date): string {
  const month = String(now.getUTCMonth() + 1).padStart(2, "0");
  return `${now.getUTCFullYear()}-${month}-01`;
}

/**
 * sync-entitlement: should the stored row stay instead of being replaced by this transaction?
 * A different purchase that is still active is never replaced by one that is ended or lower.
 */
export function keepCurrentEntitlement(
  current: EntitlementRow | null,
  incoming: { tier: Tier; originalTransactionId: string },
  now: Date,
): boolean {
  if (!current) return false;
  const currentTier = effectiveTier(current, now);
  if (currentTier === "free") return false;
  if (current.original_transaction_id === incoming.originalTransactionId) return false;
  return TIER_RANK[incoming.tier] < TIER_RANK[currentTier];
}

/** Reads the reason from the database trigger's error, e.g. "plan_locked:monthly_limit". */
export function lockReasonFromDbMessage(message: string | undefined | null): LockReason | null {
  const match = /plan_locked:(no_pass|monthly_limit)/.exec(message ?? "");
  return match ? (match[1] as LockReason) : null;
}

/** Words for the 402 answer. The app keys off `reason`, not this text. */
export function lockMessage(reason: LockReason): string {
  return reason === "no_pass"
    ? "Plans need a Starter or Unlimited pass. This reel is saved and waiting."
    : "This month's Starter plans are used. This reel is saved and waiting.";
}
