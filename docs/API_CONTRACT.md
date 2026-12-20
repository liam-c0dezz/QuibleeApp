# Quiblee API contract (Supabase)

Owner: Product & Systems manager. Source of truth for the Swift client. Matches
`supabase/migrations/0001_init.sql`, `supabase/migrations/0002_passes.sql`, `supabase/functions/*` and the `CodingKeys` in
`QuibleeCore/Sources/QuibleeCore/Models.swift`.

## 0. Global rules

- All JSON is **snake_case**. Ids are **UUID strings** (lower-case from the server; any case accepted).
- Timestamps are ISO 8601 with a timezone. Postgres sends up to 6 fractional digits, for example
  `"2026-12-15T00:34:21.465083+00:00"`. `QuibleeJSON.date(fromISO:)` already strips the fraction.
- `log_date` is a plain `"YYYY-MM-DD"` string for the user's **local** day (`DayKey`).
- The server accepts **client-generated UUIDs** for `reels.id`, `plans.id` (via `plan_id`),
  `habit_logs.id`, `plan_steps.id` and `areas.id`, because the app is local-first.
- `user_id` is never needed in a request body. Every user table defaults `user_id` to `auth.uid()`.
  If you do send it, it must equal the caller's id, or RLS rejects the row.
- Extra fields in responses (`user_id`, `updated_at`) are allowed and may be ignored by `Codable`.
- Auth header on every call: `Authorization: Bearer <supabase access token>` plus
  `apikey: <anon key>`. Anonymous sign-in counts as signed in.

## 1. Enums

| Name | Values |
|---|---|
| `reel_platform` | `instagram`, `tiktok`, `youtube`, `other` |
| `reel_status` | `captured`, `quizzed`, `planned`, `waiting`, `archived` |
| `plan_intensity` | `light`, `steady`, `full` |
| `step_anchor` | `morning`, `midday`, `afternoon`, `evening`, `night`, `anytime` |
| `pass_tier` | `free`, `starter`, `unlimited` (replaced `entitlement_tier`; old `plus` rows became `unlimited`) |

## 2. Table rows (PostgREST `/rest/v1/<table>`)

### profiles — read + update own row (no insert/delete; a trigger creates it)
```json
{ "id": "uuid (= auth user id)", "display_name": "string|null (1-60)", "timezone": "string (IANA, default \"UTC\")",
  "onboarding_done": false, "created_at": "timestamptz", "updated_at": "timestamptz" }
```

### areas → Swift `LifeArea` — full CRUD on own rows
```json
{ "id": "uuid", "user_id": "uuid", "key": "string ^[a-z][a-z0-9_]{0,31}$", "title": "string (1-40)",
  "color_index": 0, "sort": 0, "created_at": "timestamptz" }
```
A trigger creates six areas for every new user, in this order:
`body "Body" 0`, `mind "Mind" 1`, `craft "Craft" 2`, `home "Home" 3`, `people "People" 4`, `play "Play" 5`
(`key`, `title`, `color_index` = `sort`). `(user_id, key)` is unique. `color_index` is 0–11.

### reels → Swift `Reel` — full CRUD on own rows
```json
{ "id": "uuid", "user_id": "uuid", "url": "string (8-2048)", "platform": "reel_platform",
  "external_id": "string|null (1-64)", "author": "string|null (<=200)", "caption": "string|null (<=2200)",
  "thumbnail_url": "https string|null", "user_note": "string|null (<=500)", "status": "reel_status",
  "importance": "int 0-100|null", "intensity": "plan_intensity|null", "area_id": "uuid|null",
  "quiz": { "q_pull": 4, "q_fit": 4, "q_area": 1, "q_when": 3, "q_time": 2, "q_slot": 3 },
  "created_at": "timestamptz", "updated_at": "timestamptz" }
```
- `(user_id, platform, external_id)` is unique when `external_id` is not null.
- `quiz` is `null` until answered, then the flat object above (see §4).
- `waiting` means the reel was saved and quizzed, but the pass refused a plan (no pass, or Starter's month used); it has no plan yet.
- Deleting an area sets `area_id` to null; it does not delete reels.

### plans → Swift `Plan` — full CRUD on own rows (insert is limited, see §5)
```json
{ "id": "uuid", "user_id": "uuid", "reel_id": "uuid", "title": "string (1-120)",
  "summary": "string (<=600, never null, default \"\")", "created_at": "timestamptz",
  "steps": [ PlanStep ] }
```
`steps` is present in every function response. Through PostgREST, ask for
`select=*,steps:plan_steps(*)`. One plan per reel (`reel_id` is unique).

### plan_steps → Swift `PlanStep` — full CRUD on own rows
```json
{ "id": "uuid", "plan_id": "uuid", "user_id": "uuid", "sort": "int 0-99", "title": "string (1-120)",
  "detail": "string (<=600, never null, default \"\")", "anchor": "step_anchor",
  "start_minute": "int 0-1439|null (minutes after local midnight)", "duration_minutes": "int 1-240",
  "is_habit": false, "frequency": Frequency, "created_at": "timestamptz", "updated_at": "timestamptz" }
```
**Frequency** is never null (it defaults to `{"kind":"daily"}`) and is only read when
`is_habit` is true:
```json
{ "kind": "daily" }
{ "kind": "weekdays", "days": [1, 3, 5] }        // 1-7, Monday = 1, at least one day
{ "kind": "times_per_week", "count": 3 }        // 1-7
```
Extra keys are rejected (check constraint).

### habit_logs → Swift `HabitLog` — full CRUD on own rows
```json
{ "id": "uuid", "user_id": "uuid", "step_id": "uuid", "log_date": "YYYY-MM-DD", "done_at": "timestamptz" }
```
- To check a day, upsert:
  `POST /rest/v1/habit_logs?on_conflict=step_id,log_date` with the header
  `Prefer: resolution=merge-duplicates,return=representation` and the body
  `{ "id", "step_id", "log_date", "done_at" }`.
- To uncheck a day: `DELETE /rest/v1/habit_logs?step_id=eq.<id>&log_date=eq.<YYYY-MM-DD>`.
- `(step_id, log_date)` is unique. The step must belong to the caller (composite foreign key).

### entitlements → Swift `Entitlement` — read-only to the user
```json
{ "user_id": "uuid", "tier": "free|starter|unlimited", "product_id": "string|null", "expires_at": "timestamptz|null",
  "original_transaction_id": "string|null", "environment": "Production|Sandbox|Xcode|LocalTesting|null",
  "updated_at": "timestamptz" }
```
A paid tier counts only while `expires_at` is in the future. Every product is a subscription, so a paid
row with no `expires_at` is treated as not active. Only `sync-entitlement` writes it. The app reads an
unknown or retired value (`plus`) safely: `plus` as `unlimited`, anything else as `free`.

### usage_counters — read-only to the user
```json
{ "user_id": "uuid", "kind": "plans_monthly|plans_lifetime|llm_daily|ingest_daily", "period_start": "YYYY-MM-DD",
  "count": 0, "updated_at": "timestamptz" }
```
`plans_monthly` counts plans written per UTC calendar month (`period_start` is the 1st). `plans_lifetime`
is left from the old free-plan rule and no longer decides anything.

## 3. RPC (`POST /rest/v1/rpc/<name>`)

| Name | Body | Returns |
|---|---|---|
| `plan_allowance` | `{}` | `[{ "tier": "free|starter|unlimited", "plans_used": int, "monthly_limit": int|null, "remaining": int|null, "can_generate": bool, "reason": "no_pass|monthly_limit|null" }]` (`monthly_limit` and `remaining` are null for Unlimited) |
| `create_plan_with_steps` | `{ "p_reel_id": uuid, "p_title": str, "p_summary": str|null, "p_steps": [StepInput], "p_plan_id": uuid|null }` | Plan with `steps` |
| `consume_daily_quota` | `{ "p_kind": "llm_daily"|"ingest_daily", "p_limit": int }` | `bool` (used by the functions) |

`StepInput` = `{ sort, title, detail?, anchor, start_minute|null, duration_minutes, is_habit, frequency? }`,
1–5 items. Use `create_plan_with_steps` only to **upload a plan written on the device**
(`LocalPlanGenerator`). It counts against the monthly allowance and is refused without a pass,
exactly like `generate-plan`.

## 4. Quiz object (stored in `reels.quiz`, sent to `generate-plan`)

All six keys are required, integers only, no other keys.

| id | Input | Range | Meaning |
|---|---|---|---|
| `q_pull` | drag | 1–5 | How strongly the reel pulled at you |
| `q_fit` | drag | 1–5 | How close it is to the life you want |
| `q_area` | tap | 0–5 | Life area: 0 body, 1 mind, 2 craft, 3 home, 4 people, 5 play |
| `q_when` | tap | 1–4 | 1 someday, 2 this month, 3 this week, 4 today |
| `q_time` | tap | 1–4 | Minutes a day: 1 → 2, 2 → 10, 3 → 20, 4 → 45 |
| `q_slot` | tap | 0–5 | 0 morning, 1 midday, 2 afternoon, 3 evening, 4 night, 5 anytime |

Scoring (identical in `supabase/functions/_shared/scoring.ts` and `docs/PRODUCT.md` §3):
```
importance = round(100 × (0.35·(q_fit−1)/4 + 0.25·(q_pull−1)/4 + 0.25·(q_when−1)/3 + 0.15·(q_time−1)/3))
intensity  = light  if importance < 40 or q_time = 1
             full   if importance ≥ 70 and q_time ≥ 3
             steady otherwise
steps      = light 2, steady 3, full 5
anchor     = q_slot, or the area default when q_slot = anytime
             (body morning, mind evening, craft midday, home evening, people afternoon, play afternoon)
step cap   = minutes from q_time (at least 2)
```

## 5. Edge Functions (`POST /functions/v1/<name>`)

Every response is an envelope:
```json
{ "ok": true,  "data": { ... }, "error": null }
{ "ok": false, "data": null | { ... }, "error": { "code": "string", "message": "string for people" } }
```
Error codes: `bad_request` 400, `unsupported_url` 400/422, `unsupported_host` 422,
`unauthorized` 401, `plan_locked` 402, `forbidden` 403, `not_found` 404,
`method_not_allowed` 405, `conflict` 409, `payload_too_large` 413, `rate_limited` 429,
`internal` 500, `not_configured` 500/503, `verification_failed` 400, `upstream_failed` (reserved).
`message` is safe to show; it never holds internal details.

### 5.1 `ingest-reel`
Request:
```json
{ "url": "string (a link or the whole share-sheet text, <=4096)", "note": "string|null (<=500)", "id": "uuid|null" }
```
Response 201 (new) or 200 (existing):
```json
{ "reel": Reel, "duplicate": false, "metadata_source": "oembed|note|none|existing" }
```
Rules:
- An `id` that already exists for this user returns that row (`duplicate: true`). Safe to retry.
- The same video already saved (same `platform` + `external_id`) returns the saved row.
- Allowed hosts are exact: `instagram.com`, `www.instagram.com`, `m.instagram.com`, `instagr.am`,
  `tiktok.com`, `www.tiktok.com`, `m.tiktok.com`, `vm.tiktok.com`, `vt.tiktok.com`, `youtube.com`,
  `www.youtube.com`, `m.youtube.com`, `youtu.be`. Anything else → 422 `unsupported_host`.
- The server rewrites `url` to a canonical form:
  `https://www.instagram.com/reel/<code>/` (or `/p/<code>/`), `https://www.tiktok.com/@user/video/<id>`,
  `https://www.youtube.com/shorts/<id>` or `https://www.youtube.com/watch?v=<id>`.
- **TikTok short links**: the server follows the redirect to get the numeric video id. On the device,
  `ReelURLParser` stores the short code as `external_id`. When the server row comes back, replace the
  local `url` and `external_id` with the server's. If the redirect cannot be followed, the short URL
  is kept with `external_id: null`.
- `status` is `captured`. 429 `rate_limited` after 200 ingests per user per UTC day.

### 5.2 `generate-plan`
Request:
```json
{ "reel_id": "uuid", "quiz": { "q_pull": 4, "q_fit": 4, "q_area": 1, "q_when": 3, "q_time": 2, "q_slot": 3 },
  "plan_id": "uuid|null" }
```
Response 201 (new) or 200 (existing):
```json
{ "reel": Reel, "plan": Plan /* with steps, sorted by sort */, "source": "model|fallback|existing" }
```
Response 402 when there is no active pass, or a Starter pass has used this UTC month's 10 plans. The
reel is saved with its quiz and its status becomes `waiting`:
```json
{ "ok": false, "data": { "reason": "no_pass|monthly_limit", "reel": Reel /* status "waiting" */ },
  "error": { "code": "plan_locked", "message": "..." } }
```
The app keys off `data.reason` (Swift `PlanLockReason`), not the message. The `plans` insert trigger
applies the same rule (SQLSTATE `P0402`, message `plan_locked:no_pass` or `plan_locked:monthly_limit`).
Rules:
- Idempotent per reel. If a plan already exists for `reel_id`, it is returned (`source: "existing"`),
  nothing is written and nothing is counted.
- Before the allowance check, the reel is updated with `quiz`, `importance`, `intensity`, `area_id`
  and `status: "quizzed"`. After success, `status` is `planned`.
- The AI model writes the steps when `ANTHROPIC_API_KEY` and `PLAN_MODEL` are set (at most 30 calls per user per UTC day).
  Otherwise, or on any model error, the deterministic fallback writes them (same templates as
  `LocalPlanGenerator`). Both paths are validated and placed with the same rules.
- Step placement copies `DayPlanner`: the first free 15-minute slot at or after the anchor's window
  start, around the caller's existing habit steps.

### 5.3 `sync-entitlement`
Request:
```json
{ "signed_transaction": "string (StoreKit 2 Transaction.jwsRepresentation, <=16 KB)" }
```
Response 200:
```json
{ "entitlement": Entitlement, "applied": true,
  "verification": { "chain": true, "signature": true, "root_pinned": true, "revocation_checked": false } }
```
`applied: false` means the transaction was valid but would have downgraded a different, still-active
purchase, so the current row is returned unchanged.
Errors: 400 `verification_failed`, 403 `forbidden` (the `appAccountToken` is another user's id),
409 `conflict` (the purchase is linked to another account), 503 `not_configured`.
Client rule: when purchasing, set `appAccountToken` to the Supabase user id (UUID).
Call this after every purchase, and on launch for each `Transaction.currentEntitlements`.

### 5.4 `delete-account`

`POST /functions/v1/delete-account`, no body. The caller's own token decides who is deleted; no id
is ever read from the request. It deletes that auth user, and every table row goes with it.

- Success: `data` is `{ "deleted": true }`. A user that is already gone also counts as success.
- Errors: 401 (no valid token) and 500 (nothing was removed).

The app then forgets its saved session and clears the phone.

## 6. Product identifiers (App Store Connect)

The four ids are in `QuibleeCore/Sources/QuibleeCore/ProductCatalog.swift` and
`supabase/functions/_shared/allowance.ts`; both must list the same four, and App Store Connect must
match them exactly. Prices are set in App Store Connect, not in code; the app shows whatever StoreKit
returns. **The prices below were approved by the owner on 2026-12-19.**

| Product id | Type | Tier | Intended price (US) | Trial |
|---|---|---|---|---|
| `quiblee_starter_monthly` | Auto-renewable, one subscription group | `starter` | $3.99 / month | none |
| `quiblee_starter_yearly` | Auto-renewable, same group | `starter` | $29.99 / year | none |
| `quiblee_unlimited_monthly` | Auto-renewable, same group | `unlimited` | $7.99 / month | none |
| `quiblee_unlimited_yearly` | Auto-renewable, same group | `unlimited` | $39.99 / year | 7-day free trial (introductory offer) |

Free tier: unlimited saving, no plans. Starter: 10 plans per UTC calendar month. Unlimited: no cap.
Habits, widgets and reminders work on every tier.
