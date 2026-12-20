# Quiblee backend (Supabase)

Everything server-side lives here: two SQL migrations and four Edge Functions (TypeScript on Deno).
The app works without any of this (it is local-first); this backend adds sync, AI-written plans,
server-enforced passes (no plan without a paid pass) and verified purchases.

The exact JSON shapes are in [`../docs/API_CONTRACT.md`](../docs/API_CONTRACT.md).

## What is here

```
supabase/
  migrations/0001_init.sql        tables, enums, RLS, triggers, quota functions
  migrations/0002_passes.sql      passes: free / starter / unlimited, monthly plan cap trigger
  functions/_shared/              CORS + envelope, auth, validation, quiz scoring, URL guard,
                                  oEmbed, plan building, StoreKit JWS verification, account deletion,
                                  passes and the monthly allowance (allowance.ts)
  functions/ingest-reel/          save a shared reel (+ oEmbed metadata)
  functions/generate-plan/        quiz -> importance -> plan steps (AI model, or the offline fallback)
  functions/sync-entitlement/     verify a StoreKit 2 purchase, write entitlements
  functions/delete-account/       delete the caller's auth user and, by cascade, every row they own
  functions/tests/                unit tests (deno test): core_test.ts, allowance_test.ts
```

## Setup, step by step

1. **Create a project** at supabase.com. Note the Project URL, the anon key and the service role key
   (Project Settings → API). Never put the service role key in the app.
2. **Install the CLI** and link: `npm i -g supabase`, then `supabase login`, then
   `supabase init` (only if there is no `config.toml` yet), then `supabase link --project-ref <ref>`.
3. **Run the migrations**: `supabase db push`. (Or paste `migrations/0001_init.sql`, then
   `migrations/0002_passes.sql`, into the SQL editor once each, in that order.)
4. **Turn on sign-in** (Authentication → Providers / Sign In):
   - **Anonymous sign-ins**: on. The app signs in anonymously on first launch.
   - **Apple**: on. Add your Services ID / bundle id and the key from your Apple Developer account. In the
     app, link the anonymous user to Apple later (Sign in with Apple), so nothing is lost.
   - Turn on CAPTCHA / bot protection for anonymous sign-ins if abuse appears (Supabase supports it).
5. **Set secrets** (never in code): `supabase secrets set NAME=value`

   | Secret | Needed for | Notes |
   |---|---|---|
   | `ANTHROPIC_API_KEY` | generate-plan | Optional. Without it every plan uses the offline fallback. |
   | `PLAN_MODEL` | generate-plan | The model id to call. Needed together with the key; without it every plan uses the offline fallback. |
   | `META_OEMBED_TOKEN` | ingest-reel | Optional. Meta app access token (`app_id|client_token`) with oEmbed Read. Without it, Instagram reels use the person's note. |
   | `META_GRAPH_VERSION` | ingest-reel | Optional, default `v25.0`. Format `vNN.N`. |
   | `APPLE_BUNDLE_ID` | sync-entitlement | Required for purchases, e.g. the app's bundle id. |
   | `APPLE_ROOT_CA_G3_SHA256` | sync-entitlement | Required. SHA-256 fingerprint of **Apple Root CA - G3**. Download the certificate from apple.com/certificateauthority and run `openssl x509 -inform der -in AppleRootCA-G3.cer -noout -fingerprint -sha256`. Copy the hex value. |
   | `APPLE_ALLOWED_ENVIRONMENTS` | sync-entitlement | Optional, default `Production,Sandbox`. Use `Production` alone once live, if you want. |
   | `APPLE_REQUIRE_APP_ACCOUNT_TOKEN` | sync-entitlement | Optional `true`. Rejects purchases not made with `appAccountToken = user id`. |

   `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` are provided to functions
   automatically by Supabase.
6. **Deploy the functions**:
   `supabase functions deploy ingest-reel`, `supabase functions deploy generate-plan`,
   `supabase functions deploy sync-entitlement` and `supabase functions deploy delete-account`. Keep JWT verification on (the default).
7. **App Store Connect**: create the four auto-renewable subscriptions in "Passes" below, with these
   exact ids. Set the App Store Server Notifications URL later (not built yet, see "Not done").
8. **Check it**: sign in anonymously from the app, share a YouTube Short, then answer the quiz. The plan
   comes back with `source: "model"` (key and model set) or `"fallback"`.

## Endpoints

All are `POST`, need `Authorization: Bearer <user access token>` and `apikey: <anon key>`, and
answer `{ "ok", "data", "error" }`.

| Path | Request | Success `data` | Main errors |
|---|---|---|---|
| `/functions/v1/ingest-reel` | `{ "url": "...", "note": "..."?, "id": "uuid"? }` | `{ "reel": Reel, "duplicate": bool, "metadata_source": "oembed"\|"note"\|"none"\|"existing" }` | 400, 401, 409, 422 `unsupported_host`, 429 |
| `/functions/v1/generate-plan` | `{ "reel_id": "uuid", "quiz": {q_pull,q_fit,q_area,q_when,q_time,q_slot}, "plan_id": "uuid"? }` | `{ "reel": Reel, "plan": Plan+steps, "source": "model"\|"fallback"\|"existing" }` | 400, 401, 402 `plan_locked` (`data.reason` is `no_pass` or `monthly_limit`; `data.reel` is waiting), 404, 409 |
| `/functions/v1/sync-entitlement` | `{ "signed_transaction": "<JWS>" }` | `{ "entitlement": Entitlement, "applied": bool, "verification": {...} }` | 400 `verification_failed`, 401, 403, 409, 503 |
| `/functions/v1/delete-account` | none (any body is ignored) | `{ "deleted": true }` | 401, 500 (nothing was removed) |
| `/rest/v1/rpc/plan_allowance` | `{}` | `[{ tier, plans_used, monthly_limit, remaining, can_generate, reason }]` (not enveloped; `monthly_limit` and `remaining` are null for unlimited) | 401 |
| `/rest/v1/rpc/create_plan_with_steps` | see contract §3 | Plan + steps (not enveloped) | `P0402` with message `plan_locked:no_pass` or `plan_locked:monthly_limit` |
| `/rest/v1/habit_logs?on_conflict=step_id,log_date` | HabitLog (upsert) | rows | RLS / FK errors |

Table access (`/rest/v1/<table>`) follows RLS: a user reads and writes only their own rows;
`entitlements` and `usage_counters` are read-only.

## Passes

Saving reels is free and unlimited. A plan is written only with an active paid pass:

| Tier | Plans | Product ids (auto-renewable, one subscription group) | Intended price |
|---|---|---|---|
| Free | none (saved reels wait) | none | free |
| Starter | 10 per UTC calendar month | `quiblee_starter_monthly`, `quiblee_starter_yearly` | $3.99 / month, $29.99 / year |
| Unlimited | no cap | `quiblee_unlimited_monthly`, `quiblee_unlimited_yearly` | $7.99 / month, $39.99 / year with a 7-day free trial on the yearly |

Prices and the trial live in App Store Connect only, never in code. The ids live in QuibleeCore
`ProductCatalog` and `functions/_shared/allowance.ts`; change both together. A paid row counts only while
`expires_at` is in the future (a paid row without an expiry is not active). The former `plus` tier reads as
`unlimited`. With a backend configured the app never writes a plan itself; with no backend it applies the
same rule on the phone (QuibleeCore `PlanAllowance`).

## Security notes, in plain logic

- **RLS on every table.** If `user_id` is not the caller, the row is invisible and cannot be written.
  Child rows use composite foreign keys `(id, user_id)`, so a plan, step or log cannot point at
  someone else's row even by guessing ids.
- **The pass is checked in the database.** A `BEFORE INSERT` trigger on `plans` refuses every plan
  without an active pass, and the 11th plan of a UTC calendar month on Starter. It counts plans in
  `usage_counters` (kind `plans_monthly`, `period_start` = first of the UTC month). Deleting a plan does
  not give the count back; a failed insert rolls the count back. `generate-plan` checks the same rule
  first (`_shared/allowance.ts`) so it can mark the reel waiting and say why.
- **Entitlements are written only by the service role** inside `sync-entitlement`, after JWS checks.
- **SSRF:** `ingest-reel` only contacts exact allow-listed hosts over https on port 443, follows
  redirects by hand (max 3, each re-checked), uses fixed oEmbed endpoint hosts, has a 4 s timeout and
  reads at most 256 KB.
- **Deleting an account** (`delete-account`, App Store guideline 5.1.1(v)): the user to delete is taken
  only from the caller's verified token, never from the request. The service role deletes that auth user,
  and every table references `auth.users` with `on delete cascade`, so the profile, areas, reels, plans,
  steps, habit logs, entitlement and usage counters are removed with it. A user that is already gone counts
  as success, so a retry is safe. It does not cancel an App Store subscription. Function logs and database
  backups follow the project's own retention.
- **Errors never leak internals:** the client gets a code and a plain message. Details go to function logs.
- **Rate limits:** 200 ingests and 30 AI model calls per user per UTC day (`consume_daily_quota`). Supabase
  also applies its own Auth rate limits. If abuse appears, add per-IP limits at the edge and CAPTCHA on
  anonymous sign-in.
- **Untrusted text to the model:** captions go into a `<reel>` block marked as data. The model's answer is
  schema-checked and every number and length is clamped before it reaches the database.

## Verified here vs not

Verified in this workspace (Linux, no Supabase stack):
- The migration applies on PostgreSQL 16 with a stub `auth` schema, and the behaviour tests pass: RLS
  isolation, read-only entitlements, no refund on delete, an atomic plan RPC with rollback, frequency
  validation, habit-log upsert, the daily quota and the default areas.
- `0002_passes.sql` applies on top of `0001_init.sql` on PostgreSQL 16 (stub `auth` schema): an old
  `plus` row becomes `unlimited`; free is refused (`plan_locked:no_pass`) through the RPC and through a
  direct insert; Starter allows 10 then `plan_locked:monthly_limit`; deleting a plan gives nothing back;
  last month's count does not apply; ended and undated passes are refused; unlimited has no cap; new users
  still get a free row; users still cannot write `entitlements`; RLS stays on.
- `deno check` passes on all four functions, `deno lint` is clean, and the 27 unit tests pass (scoring,
  URL/SSRF, plan fallback and placement, model-output clamping, StoreKit verification on a synthetic chain,
  account deletion against a fake admin client, passes and the monthly allowance).
- Deleting a row from the stub `auth.users` on PostgreSQL 16 removes that user's rows from all eight tables
  and leaves another user's rows untouched; nothing blocks the delete.

Not verified (needs a real project or device):
- Live oEmbed responses from TikTok, YouTube and Meta, and the TikTok short-link redirect shape.
- A real AI model call (no key here). The SDK types for `fallbacks` and `output_config` were checked by `deno check`.
- StoreKit JWS from a real sandbox purchase, the Apple Root CA G3 fingerprint, and Apple's marker OIDs
  (`1.2.840.113635.100.6.11.1` for the leaf, `1.2.840.113635.100.6.2.1` for the intermediate), which
  were recalled from Apple's App Store Server Library and not re-checked from here.
- A real `auth.admin.deleteUser` call from `delete-account` (types checked by `deno check` only).
- Supabase-specific behaviour (`auth.getUser`, PostgREST error codes such as `P0402` passing through,
  `on delete set null (column)`, which needs Postgres 15+).

## Not done yet (next steps)

- App Store Server Notifications v2 endpoint (renewals, refunds and expiry without the app open).
- Optional: a nightly job that marks lapsed subscriptions `free` (the code already treats a past
  `expires_at` as no pass, so this is cosmetic).
