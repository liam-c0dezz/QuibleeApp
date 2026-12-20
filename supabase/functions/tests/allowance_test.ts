// Unit tests for the plan allowance rule. Run: deno test --allow-net=registry.npmjs.org tests
import { assertEquals } from "jsr:@std/assert@1";
import {
  decidePlanAllowance,
  effectiveTier,
  type EntitlementRow,
  keepCurrentEntitlement,
  lockReasonFromDbMessage,
  monthlyLimit,
  STARTER_MONTHLY_PLANS,
  tierForProduct,
  utcMonthStart,
} from "../_shared/allowance.ts";

const NOW = new Date("2026-12-18T12:00:00Z");
const FUTURE = "2027-01-18T12:00:00Z";
const PAST = "2026-12-17T12:00:00Z";

const row = (tier: string, expires_at: string | null, original_transaction_id = "1"): EntitlementRow => ({
  tier,
  expires_at,
  original_transaction_id,
});

Deno.test("allowance: free (or no row) is refused with no_pass", () => {
  for (const entitlement of [null, row("free", null), row("free", FUTURE)]) {
    const d = decidePlanAllowance({ entitlement, plansThisMonth: 0, now: NOW });
    assertEquals(d.allowed, false);
    if (!d.allowed) assertEquals(d.reason, "no_pass");
  }
});

Deno.test("allowance: starter allows 10 a month, then monthly_limit", () => {
  const starter = row("starter", FUTURE);
  for (let used = 0; used < STARTER_MONTHLY_PLANS; used++) {
    const d = decidePlanAllowance({ entitlement: starter, plansThisMonth: used, now: NOW });
    assertEquals(d.allowed, true, `used ${used}`);
    assertEquals(d.remaining, STARTER_MONTHLY_PLANS - used);
  }
  const full = decidePlanAllowance({ entitlement: starter, plansThisMonth: 10, now: NOW });
  assertEquals(full.allowed, false);
  if (!full.allowed) assertEquals(full.reason, "monthly_limit");
  assertEquals(decidePlanAllowance({ entitlement: starter, plansThisMonth: 50, now: NOW }).remaining, 0);
});

Deno.test("allowance: unlimited always allows and reports no cap", () => {
  const d = decidePlanAllowance({ entitlement: row("unlimited", FUTURE), plansThisMonth: 9999, now: NOW });
  assertEquals(d, { allowed: true, tier: "unlimited", used: 9999, limit: null, remaining: null });
});

Deno.test("allowance: an ended, undated, unknown or garbage pass is free", () => {
  for (const entitlement of [row("unlimited", PAST), row("starter", null), row("plus", FUTURE), row("unlimited", "soon")]) {
    const d = decidePlanAllowance({ entitlement, plansThisMonth: 0, now: NOW });
    assertEquals(d.allowed, false);
    if (!d.allowed) assertEquals(d.reason, "no_pass");
  }
  assertEquals(effectiveTier(row("starter", NOW.toISOString()), NOW), "free");
});

Deno.test("allowance: bad counts never unlock more", () => {
  const starter = row("starter", FUTURE);
  assertEquals(decidePlanAllowance({ entitlement: starter, plansThisMonth: -5, now: NOW }).remaining, 10);
  assertEquals(decidePlanAllowance({ entitlement: starter, plansThisMonth: Number.NaN, now: NOW }).remaining, 10);
});

Deno.test("allowance: month start is the UTC month, so the count resets on the 1st", () => {
  assertEquals(utcMonthStart(new Date("2026-12-31T23:59:59Z")), "2026-12-01");
  assertEquals(utcMonthStart(new Date("2027-01-01T00:00:00Z")), "2027-01-01");
  // 1 a.m. on Jan 1 in UTC+2 is still December in UTC.
  assertEquals(utcMonthStart(new Date("2027-01-01T01:00:00+02:00")), "2026-12-01");
});

Deno.test("products: four ids map to tiers; old and unknown ids do not", () => {
  assertEquals(tierForProduct("quiblee_starter_monthly"), "starter");
  assertEquals(tierForProduct("quiblee_starter_yearly"), "starter");
  assertEquals(tierForProduct("quiblee_unlimited_monthly"), "unlimited");
  assertEquals(tierForProduct("quiblee_unlimited_yearly"), "unlimited");
  assertEquals(tierForProduct("quiblee_plus_lifetime"), null);
  assertEquals(tierForProduct("toString"), null);
  assertEquals([monthlyLimit("free"), monthlyLimit("starter"), monthlyLimit("unlimited")], [0, 10, null]);
});

Deno.test("sync: an active different purchase is not replaced by a lower or ended one", () => {
  const current = row("unlimited", FUTURE, "A");
  assertEquals(keepCurrentEntitlement(current, { tier: "starter", originalTransactionId: "B" }, NOW), true);
  assertEquals(keepCurrentEntitlement(current, { tier: "free", originalTransactionId: "B" }, NOW), true);
  assertEquals(keepCurrentEntitlement(current, { tier: "unlimited", originalTransactionId: "B" }, NOW), false);
  // Same subscription (renewal, downgrade, expiry) always updates.
  assertEquals(keepCurrentEntitlement(current, { tier: "free", originalTransactionId: "A" }, NOW), false);
  // Nothing active to protect.
  assertEquals(keepCurrentEntitlement(row("unlimited", PAST, "A"), { tier: "starter", originalTransactionId: "B" }, NOW), false);
  assertEquals(keepCurrentEntitlement(null, { tier: "starter", originalTransactionId: "B" }, NOW), false);
});

Deno.test("db: the trigger's error text yields the lock reason", () => {
  assertEquals(lockReasonFromDbMessage("plan_locked:monthly_limit"), "monthly_limit");
  assertEquals(lockReasonFromDbMessage("ERROR: plan_locked:no_pass"), "no_pass");
  assertEquals(lockReasonFromDbMessage("duplicate key"), null);
  assertEquals(lockReasonFromDbMessage(undefined), null);
});
