// Unit tests for the pure parts of the Edge Functions. Run: deno test --allow-net=registry.npmjs.org supabase/functions/tests
// (No network calls are made by the tests themselves; npm/jsr resolution may need the registry.)
import { assert, assertEquals, assertRejects, assertThrows } from "jsr:@std/assert@1";
import * as x509 from "npm:@peculiar/x509@1";
import { deleteAccount } from "../_shared/account.ts";
import { HttpError } from "../_shared/http.ts";
import { fallbackPlan, placeSteps, validateModelPlan } from "../_shared/plan.ts";
import { extractFirstUrl, parseReelUrl } from "../_shared/reel_url.ts";
import { parseQuiz, scoreQuiz } from "../_shared/scoring.ts";
import { APPLE_INTERMEDIATE_OID, APPLE_LEAF_OID, verifyStoreKitJWS } from "../_shared/storekit.ts";

// ---------------------------------------------------------------- scoring
Deno.test("scoring: maximum answers give 100, a full plan, chosen anchor", () => {
  const r = scoreQuiz(parseQuiz({ q_pull: 5, q_fit: 5, q_area: 0, q_when: 4, q_time: 4, q_slot: 0 }));
  assertEquals(r.importance, 100);
  assertEquals(r.intensity, "full");
  assertEquals(r.areaKey, "body");
  assertEquals(r.anchor, "morning");
  assertEquals(r.stepCount, 5);
  assertEquals(r.minutesPerDay, 45);
});

Deno.test("scoring: minimum answers give 0 and a light plan", () => {
  const r = scoreQuiz(parseQuiz({ q_pull: 1, q_fit: 1, q_area: 5, q_when: 1, q_time: 1, q_slot: 5 }));
  assertEquals(r.importance, 0);
  assertEquals(r.intensity, "light");
  assertEquals(r.areaKey, "play");
  assertEquals(r.anchor, "afternoon"); // anytime -> play's default anchor
});

Deno.test("scoring: worked example from PRODUCT.md", () => {
  // fit 4 -> .75, pull 4 -> .75, when 3 -> .667, time 2 -> .333
  // 100 * (.35*.75 + .25*.75 + .25*.6667 + .15*.3333) = 66.67 -> 67 ; time 2 -> steady
  const r = scoreQuiz(parseQuiz({ q_pull: 4, q_fit: 4, q_area: 1, q_when: 3, q_time: 2, q_slot: 3 }));
  assertEquals(r.importance, 67);
  assertEquals(r.intensity, "steady");
  assertEquals(r.anchor, "evening");
});

Deno.test("scoring: 2-minute day always gives a light plan even at high importance", () => {
  const r = scoreQuiz(parseQuiz({ q_pull: 5, q_fit: 5, q_area: 2, q_when: 4, q_time: 1, q_slot: 1 }));
  assertEquals(r.importance, 85);
  assertEquals(r.intensity, "light");
});

Deno.test("scoring: rejects unknown keys, missing keys and out-of-range values", () => {
  const good = { q_pull: 3, q_fit: 3, q_area: 0, q_when: 2, q_time: 2, q_slot: 0 };
  assertThrows(() => parseQuiz({ ...good, q_evil: 1 }), HttpError);
  assertThrows(() => parseQuiz({ ...good, q_pull: 6 }), HttpError);
  assertThrows(() => parseQuiz({ ...good, q_fit: 2.5 }), HttpError);
  const { q_slot: _drop, ...missing } = good;
  assertThrows(() => parseQuiz(missing), HttpError);
  assertThrows(() => parseQuiz([1, 2]), HttpError);
});

// ---------------------------------------------------------------- URLs
Deno.test("url: instagram reel with tracking is canonicalised", () => {
  const r = parseReelUrl("Look https://www.instagram.com/reel/C0dE_x-1/?igsh=abc123 wow");
  assertEquals(r, { platform: "instagram", url: "https://www.instagram.com/reel/C0dE_x-1/", externalId: "C0dE_x-1", needsResolve: false });
});

Deno.test("url: tiktok long link, short link, and youtube variants", () => {
  assertEquals(parseReelUrl("https://www.tiktok.com/@cook.with.me/video/7312345678901234567?_r=1&_t=x").externalId, "7312345678901234567");
  const short = parseReelUrl("https://vm.tiktok.com/ZMabc123/");
  assertEquals(short.needsResolve, true);
  assertEquals(short.externalId, null);
  assertEquals(parseReelUrl("https://youtube.com/shorts/dQw4w9WgXcQ?si=xyz").url, "https://www.youtube.com/shorts/dQw4w9WgXcQ");
  assertEquals(parseReelUrl("https://youtu.be/dQw4w9WgXcQ?si=1").externalId, "dQw4w9WgXcQ");
  assertEquals(parseReelUrl("http://m.youtube.com/watch?v=dQw4w9WgXcQ&t=10").url, "https://www.youtube.com/watch?v=dQw4w9WgXcQ");
});

Deno.test("url: SSRF guard refuses other hosts, look-alikes, ports and credentials", () => {
  const bad = [
    "https://evil.com/reel/abc",
    "https://instagram.com.evil.com/reel/abcde",
    "https://evilinstagram.com/reel/abcde",
    "https://169.254.169.254/latest/meta-data",
    "https://localhost/reel/abcde",
    "https://www.instagram.com:8443/reel/abcde",
    "https://user:pass@www.instagram.com/reel/abcde",
    "ftp://www.instagram.com/reel/abcde",
    "javascript:alert(1)",
  ];
  for (const u of bad) assertThrows(() => parseReelUrl(u), HttpError, undefined, u);
});

Deno.test("url: bare host in share text is found", () => {
  assertEquals(extractFirstUrl("saw this instagram.com/reel/ABCDE1 today"), "https://instagram.com/reel/ABCDE1");
  assertEquals(extractFirstUrl("no link here"), null);
});

// ---------------------------------------------------------------- plans
const reel = { caption: "5 minute mobility flow for desk workers\n#fitness", userNote: null, author: "a", platform: "tiktok" };

Deno.test("plan: fallback mirrors the Swift generator and respects the daily minutes", () => {
  const result = scoreQuiz(parseQuiz({ q_pull: 4, q_fit: 4, q_area: 0, q_when: 3, q_time: 2, q_slot: 0 }));
  const draft = fallbackPlan(reel, result, "Body");
  assertEquals(draft.title, "5 minute mobility flow for desk workers");
  assertEquals(draft.summary, "A first try, then a repeat you can keep, for your Body area.");
  assertEquals(draft.steps.length, 3);
  const rows = placeSteps(draft, result, []);
  assert(rows.every((s) => s.duration_minutes <= 10));
  assertEquals(rows[1].anchor, "morning");
  assertEquals(rows[1].is_habit, true);
  assertEquals(rows[0].anchor, "anytime");
  // no overlaps, all on the 15-minute grid
  for (const s of rows) assertEquals(s.start_minute % 15, 0);
});

Deno.test("plan: placement steps around existing habits", () => {
  const result = scoreQuiz(parseQuiz({ q_pull: 5, q_fit: 5, q_area: 0, q_when: 4, q_time: 4, q_slot: 0 }));
  const rows = placeSteps(fallbackPlan(reel, result, "Body"), result, [[420, 450]]);
  const habit = rows.find((r) => r.anchor === "morning")!;
  assertEquals(habit.start_minute, 450);
});

Deno.test("plan: model output is clamped, trimmed and forced to hold a habit", () => {
  const result = scoreQuiz(parseQuiz({ q_pull: 3, q_fit: 3, q_area: 1, q_when: 2, q_time: 2, q_slot: 3 }));
  const out = validateModelPlan({
    title: "  Read before bed  ",
    summary: "x",
    steps: [
      { title: "Pick a book", detail: "", is_habit: false, minutes: 999, frequency: "daily", days: [], times_per_week: 0 },
      { title: "Read 2 pages", detail: "", is_habit: false, minutes: 2, frequency: "weekdays", days: [9, 1, 1], times_per_week: 0 },
      { title: "Extra", detail: "", is_habit: true, minutes: 5, frequency: "times_per_week", days: [], times_per_week: 12 },
      { title: "Too many", detail: "", is_habit: true, minutes: 5, frequency: "daily", days: [], times_per_week: 0 },
    ],
  }, result)!;
  assertEquals(out.title, "Read before bed");
  assertEquals(out.steps.length, result.stepCount);
  assertEquals(out.steps[2].frequency, { kind: "times_per_week", count: 7 });
  const rows = placeSteps(out, result, []);
  assertEquals(rows[0].duration_minutes, 10);
  assert(validateModelPlan({ title: "", summary: "", steps: [] }, result) === null);
});

// ---------------------------------------------------------------- StoreKit JWS (synthetic chain)
const ALG = { name: "ECDSA", namedCurve: "P-256", hash: "SHA-256" } as const;
const marker = (oid: string) => new x509.Extension(oid, false, new Uint8Array([0x05, 0x00]));
const b64url = (b: Uint8Array) => btoa(String.fromCharCode(...b)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const der = (c: x509.X509Certificate) => btoa(String.fromCharCode(...new Uint8Array(c.rawData)));

async function makeChain() {
  const nb = new Date(Date.now() - 86_400_000), na = new Date(Date.now() + 86_400_000 * 365);
  const rootKeys = await crypto.subtle.generateKey(ALG, true, ["sign", "verify"]);
  const root = await x509.X509CertificateGenerator.createSelfSigned({
    serialNumber: "01", name: "CN=Test Root", notBefore: nb, notAfter: na, signingAlgorithm: ALG, keys: rootKeys,
    extensions: [new x509.BasicConstraintsExtension(true, 2, true)],
  });
  const intKeys = await crypto.subtle.generateKey(ALG, true, ["sign", "verify"]);
  const intermediate = await x509.X509CertificateGenerator.create({
    serialNumber: "02", subject: "CN=Test WWDR", issuer: root.subject, notBefore: nb, notAfter: na, signingAlgorithm: ALG,
    publicKey: intKeys.publicKey, signingKey: rootKeys.privateKey,
    extensions: [new x509.BasicConstraintsExtension(true, 0, true), marker(APPLE_INTERMEDIATE_OID)],
  });
  const leafKeys = await crypto.subtle.generateKey(ALG, true, ["sign", "verify"]);
  const leaf = await x509.X509CertificateGenerator.create({
    serialNumber: "03", subject: "CN=Test Leaf", issuer: intermediate.subject, notBefore: nb, notAfter: na,
    signingAlgorithm: ALG, publicKey: leafKeys.publicKey, signingKey: intKeys.privateKey, extensions: [marker(APPLE_LEAF_OID)],
  });
  const pin = [...new Uint8Array(await crypto.subtle.digest("SHA-256", root.rawData))].map((b) => b.toString(16).padStart(2, "0")).join(":");
  return { root, intermediate, leaf, leafKeys, pin };
}

async function sign(chain: Awaited<ReturnType<typeof makeChain>>, payload: unknown, x5c?: string[]) {
  const enc = new TextEncoder();
  const h = b64url(enc.encode(JSON.stringify({ alg: "ES256", x5c: x5c ?? [der(chain.leaf), der(chain.intermediate), der(chain.root)] })));
  const p = b64url(enc.encode(JSON.stringify(payload)));
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, chain.leafKeys.privateKey, enc.encode(`${h}.${p}`)));
  return `${h}.${p}.${b64url(sig)}`;
}

const tx = {
  transactionId: "2000000000000001", originalTransactionId: "2000000000000001", bundleId: "app.quiblee.ios",
  productId: "quiblee_unlimited_yearly", expiresDate: Date.now() + 7 * 86_400_000, signedDate: Date.now(), environment: "Sandbox",
};

Deno.test("storekit: valid synthetic chain verifies", async () => {
  const chain = await makeChain();
  const out = await verifyStoreKitJWS(await sign(chain, tx), chain.pin);
  assertEquals(out.productId, "quiblee_unlimited_yearly");
});

Deno.test("storekit: wrong root pin, tampered payload, reordered chain are rejected", async () => {
  const chain = await makeChain();
  const other = await makeChain();
  const jws = await sign(chain, tx);
  await assertRejects(() => verifyStoreKitJWS(jws, other.pin));
  const [h, , s] = jws.split(".");
  const forged = b64url(new TextEncoder().encode(JSON.stringify({ ...tx, productId: "quiblee_starter_monthly" })));
  await assertRejects(() => verifyStoreKitJWS(`${h}.${forged}.${s}`, chain.pin));
  const swapped = await sign(chain, tx, [der(chain.intermediate), der(chain.leaf), der(chain.root)]);
  await assertRejects(() => verifyStoreKitJWS(swapped, chain.pin));
  await assertRejects(() => verifyStoreKitJWS("a.b", chain.pin));
  await assertRejects(() => verifyStoreKitJWS(jws, ""));
});

Deno.test("storekit: leaf signed by a foreign intermediate is rejected", async () => {
  const chain = await makeChain();
  const other = await makeChain();
  const mixed = await sign(other, tx, [der(other.leaf), der(chain.intermediate), der(chain.root)]);
  await assertRejects(() => verifyStoreKitJWS(mixed, chain.pin));
});

// ---------------------------------------------------------------- account deletion
Deno.test("account: deletes exactly the id it is given and reports success", async () => {
  const seen: string[] = [];
  const admin = { deleteUser: (id: string) => (seen.push(id), Promise.resolve({ error: null })) };
  assertEquals(await deleteAccount("11111111-1111-4111-8111-111111111111", admin), { deleted: true });
  assertEquals(seen, ["11111111-1111-4111-8111-111111111111"]);
});

Deno.test("account: a user that is already gone counts as deleted (safe to retry)", async () => {
  const admin = { deleteUser: () => Promise.resolve({ error: { status: 404, message: "User not found" } }) };
  assertEquals(await deleteAccount("11111111-1111-4111-8111-111111111111", admin), { deleted: true });
});

Deno.test("account: a failed or thrown delete becomes a 500 that leaks no detail", async () => {
  const failing = { deleteUser: () => Promise.resolve({ error: { status: 500, message: "db: constraint xyz" } }) };
  const throwing = { deleteUser: () => Promise.reject(new Error("socket hang up")) };
  for (const admin of [failing, throwing]) {
    const err = await assertRejects(() => deleteAccount("11111111-1111-4111-8111-111111111111", admin), HttpError);
    assertEquals(err.status, 500);
    assertEquals(err.code, "internal");
    assert(!/constraint|socket/.test(err.message));
  }
});
