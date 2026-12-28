# Quiblee — PRODUCT.md

Owner: Product & Systems manager. Read BRIEF.md first. This file says **what** the app does and
**why**. DESIGN.md says how it looks. API_CONTRACT.md says the exact data shapes.

How to read the evidence tags:
- **[S]**: the figure comes from a search-result snippet only. The page itself could not be opened
  here, because the network proxy blocked every page fetch tried (revenuecat.com, screensdesign.com,
  developers.facebook.com, developers.tiktok.com).
- **[V]**: vendor data (RevenueCat, Adapty, Superwall and others sell the tools they measure). Treat it as directional.
- **[R]**: peer-reviewed research.
- **[J]**: my judgement, with no outside source.

**The words on screen are weather words.** They name the same things as before; ids, prices and
rules did not change.

| On screen | What it is |
|---|---|
| Cloud | A saved reel |
| Rain, drop | A plan, and one step of it |
| Sky (Home) | The sky map: every cloud with its drops under it |
| Drift | Today: the drops due today |
| Climate | Progress: the last seven days |
| Drizzle | The Starter pass: 10 plans per calendar month |
| Downpour | The Unlimited pass |
| Quib | The mascot, a cloud |

In this file "Starter" and "Unlimited" are used where the product ids, the server or the code are
meant, and "Drizzle" and "Downpour" where the screen is meant.

The rule in §5 (saving is free, a plan needs a pass) is the owner's own instruction. The pass
**prices in §5 were approved by the owner on 2026-12-19.** The benchmarks behind them are kept
so the reasoning can be checked and the numbers tested later.

---

## 1. The core loop (plain logic)

1. **Reel sent in.** The person taps Share in Instagram, TikTok or YouTube, then taps Quiblee, or
   pastes a link in the app with "Add a reel". Saving is free and works offline.
2. **It becomes a cloud.** The reel appears on the sky map as a cloud. It has no plan yet, so it is
   a dimmed holding cloud with "Make it rain" under it.
3. **Asking for a plan.** Tapping "Make it rain", or asking on the reel's plan screen:
   - with a pass that has room (Downpour, or Drizzle with plans left this month), the quiz opens;
   - without one, the paywall opens. "Not now" closes it; the reel stays saved as a cloud.
4. **Quiz.** Six one-tap questions (§3), about 15 seconds.
5. **Plan.** The answers give an importance score, a life area and a size (light, steady or full):
   2, 3 or 5 concrete steps (§4). While it is written the sky turns to rain ("Writing your plan").
6. **Plan ready.** A sheet shows the first step and offers one daily nudge. The steps hang under
   the cloud as drops.
7. **Doing a step.** Tapping a drop opens its focus sheet: a timer for its minutes, "Make it
   smaller" (a one- or two-minute version of the same step), "Not today" (it moves to tomorrow), and
   the original reel. "Done" checks it off and opens the step-done sheet with the next step. Drift
   lets a person check drops off quickly without the timer.
8. **Habit.** When a plan's other steps are done, its last step repeats as a habit and shows in
   Climate with "Did it today". A missed day is fog, and fog resets nothing.

If the person stops at any point, nothing is lost: the reel stays a cloud, answers are kept, and a
written plan stays written.

### The screens after onboarding

The app is light-mode only. Every screen sits on a sky; text is ink on frosted white cards.

| Screen | What is on it |
|---|---|
| **Home (the sky map)** | Each saved reel is a cloud; a plan's steps hang under it as drops; a reel without a plan is a dimmed holding cloud with "Make it rain". The sky is rain while drops are due, clear when they are done or nothing is saved, overcast when clouds are only holding. A dock with Drift, Climate and "add a reel"; zoom and Settings at the top. Quib only visits for a few seconds after something happens. |
| **Send your first reel** | A pop-up over the empty sky. No close, no "Later", no tap-outside dismissal. It stays until the first reel exists. |
| **Add a reel** | Clear sky. Paste a link, one line about what it is ("Quiblee cannot watch the video, so the plan is written from this line and your answers."), "Save as a cloud". |
| **Paywall** | Dusk sky. Opens when a person asks for a plan without a pass, or from Settings. An umbrella picture, then one frosted sheet with Drizzle and Downpour, monthly or yearly, prices from the App Store. The offer button is sun yellow. "Not now" is always there. No mascot. |
| **Quiz** | Overcast sky. Six questions with a live importance number on a frosted card with a sun-yellow bar. Answers are frosted cards; the picked one is sky blue. No mascot. |
| **Writing your plan** | Rain sky. The cloud picture, three lines ticking in ("Reading your answers", "Sizing the steps", "Placing them in your day"), a sun-yellow bar. |
| **Plan ready** | The first step, the daily nudge switch, start the first step or go back to the sky. |
| **Plan (one reel)** | Area and importance, the steps as cards (tap to focus), keep it as a habit, open the original reel, archive. A holding state without a plan. |
| **Step focus** | The step, why it matters, a real timer, Done, "Make it smaller", "Not today", the reel. |
| **Step done** | Progress, the next step, do the next one now. |
| **Drift (today)** | The date, "Today, drifting.", "n/m" with a filling bar, and today's drops as floating cards that can be dragged, flung and checked off. With Reduce Motion they are a plain list. |
| **Climate (progress)** | "Your week of skies.": one small sky per day (clear for a day with a step done, rain for today while drops are due, fog for a day with no record), drops done, minutes and clouds saved in 7 days, "Saved versus done", habits. No streak that resets. |
| **Settings** | Clear sky, frosted cards. Name, daily nudge, haptics, pass status ("Downpour is on", "Drizzle is on" with plans left, or "See passes"), Climate, Widgets, Acknowledgements, manage subscription, restore, privacy, terms, erase everything, the version. No mascot and no mascot options. |

Home, Drift, Climate, onboarding, the plan screen and the focus sheets are described from their
own source files as they stood when this was written.

---

## 2. Onboarding

### 2.1 Onboarding or no onboarding?

| Option | For | Against |
|---|---|---|
| No onboarding (straight to an empty map) | Fastest to the app. Apple's HIG asks for onboarding that is fast. | The value needs a first action (sending a reel from *another* app). An empty map teaches nothing. Nobody learns why a plan helps before being asked to pay for one. |
| Short, question-led onboarding | The person sees their own saving habit as a number, sees what Quiblee does with one reel, and makes one small choice before the app asks anything of them. | More screens to build. Every screen can lose people. |

**Pick: a ten-slide qualifying onboarding, under a minute, no typing, no account, no skip, no
paywall inside it.** Reasoning, in plain logic:
- Quiblee does nothing until a reel arrives from outside, so onboarding must end on that action.
- Most apps with an onboarding paywall never ask the user anything. Mobbin's study found 71% do not,
  and its average flow is 25 screens (range 3–187) [S]. A short flow that asks a few real questions
  is both possible and different from the crowd.
- The owner's rule is that a plan cannot be written before paying. So the paywall belongs at the
  moment a plan is asked for, on the person's own reel, where its value is plain, not in the middle
  of setup.

### 2.2 Onboarding plan and reasoning

Ten slides (`OnboardingFlow`). Each has its own sky, and Quib, the cloud, flies from slide to slide.
There is no skip: every slide is short, and the answers feed the app later.

1. **Intro and welcome (slides 1 and 2).** *Why:* they say what the app is for in a line and
   introduce the one metaphor: a saved reel is a cloud, a plan is rain.
2. **Four questions (slides 3 to 6).** "Do you send yourself motivational reels?", "How many on a
   normal day?", "How often do you act on one?", "Do you know the next step after you save?" One
   tap each. *Why:* the answers decide whether Quiblee fits this person at all. They are stored
   (`MotivationAnswers`) and reused in Climate.
3. **The forecast (slide 7).** The four answers read back as a forecast: pressure (how often
   something makes them hit save), rainfall (how often a saved reel turns into doing) and
   visibility (whether they know the next step), with one line such as "Heavy cloud, almost no
   rain." *Why:* it names where things stall, in their own answers, not a made-up statistic.
4. **How rain works (slide 8).** What happens to one reel. *Why:* before asking for anything, the
   person sees the mechanism, so the later paywall is not a surprise.
5. **One small commitment (slide 9).** A time of day (morning, midday or evening), which also sets
   the nudge time. *Why:* a small, specific choice of when is the best-supported lever found for
   turning an intention into action: implementation intentions had d = 0.65 on goal attainment
   across 94 tests (Gollwitzer & Sheeran 2006) [R][S].
6. **First action (slide 10, then the pop-up).** "Send your first reel". The sky map opens with
   the pop-up, which cannot be closed until a reel exists. *Why:* the product only starts with a
   real reel.

**Where the paywall is:** not in onboarding. It appears the first time the person asks for a plan
on a reel they sent themselves. "Not now" keeps the reel saved as a cloud.

### 2.3 Where sign-in sits

- **Now:** the app keeps everything on the phone, and with Supabase configured it signs in
  anonymously in the background (Supabase anonymous auth). There is no sign-in screen.
- **Planned, not built:** Sign in with Apple, offered after the first real plan or from Settings. The
  anonymous user would be *linked* to Apple, not replaced, so no data moves. [J]

### 2.4 The example reel

Slide 8 shows what happens to one reel as a staged example; at the time of writing the onboarding
does not write a demo plan. `AppState.planDemo` and the rule that a reel saved at
`https://quiblee.app/demo` never counts as a saved reel or against the allowance are still in the
code, so an example plan can be brought back without touching the pass rule.

---

## 3. The importance quiz

Six questions. Each takes one tap or one drag. The question ids are exactly what is stored in
`reels.quiz` (API_CONTRACT §4).

| id | Question | Input | Answers → value |
|---|---|---|---|
| `q_pull` | "How hard did this pull at you?" | 1-to-5 scale | 1 "Barely" … 5 "Hard" |
| `q_fit` | "How close is it to the life you want?" | 1-to-5 scale | 1 "Not close" … 5 "Exactly it" |
| `q_area` | "Where does it belong?" | Tap 1 of 6 | 0 Body, 1 Mind, 2 Craft, 3 Home, 4 People, 5 Play |
| `q_when` | "When would you actually start?" | Tap 1 of 4 | 1 Someday, 2 This month, 3 This week, 4 Today |
| `q_time` | "How much of a day can it have?" | Tap 1 of 4 | 1 → 2 min, 2 → 10 min, 3 → 20 min, 4 → 45 min |
| `q_slot` | "When in your day?" | Tap 1 of 6 | 0 Morning, 1 Midday, 2 Afternoon, 3 Evening, 4 Night, 5 Wherever it fits |

How the quiz runs:
- One question per screen. Every question starts on a middle answer, so "Next question" always works.
- If the reel arrived with no caption and no note, one optional page comes first: "What is this reel
  about?" One line, in the person's own words.
- The quiz opens only when a pass has room for a plan (§5). It has no mascot. It sits on an
  overcast sky; answers are frosted cards and the picked one is sky blue.
- While answering, a frosted card shows a big importance number (0 to 100) rolling to its new value
  over a sun-yellow bar, the plan size ("3-step plan") changes, and one plain line answers each pick
  ("Ooh, that matters."). Each tap plays one selection haptic. Answers slide in one after another;
  pages slide forward and back (they fade with Reduce Motion).
- "Later" closes the quiz and keeps the reel saved, unanswered.
- After the last question the sky turns to rain while the plan is written ("Writing your plan").
  Then the quiz closes and the drops appear under the cloud; after the first plan ever, the
  plan-ready sheet opens.
- If the pass refuses the plan after all (the server has the final say), no plan is shown: the reel
  stays saved and waiting and the paywall opens. If writing fails, the last question comes back with
  the reason and "Try again"; the answers are kept.

### Scoring (identical to `supabase/functions/_shared/scoring.ts`)

1. Scale each answer to 0–1: `pull = (q_pull−1)/4`, `fit = (q_fit−1)/4`, `when = (q_when−1)/3`, `time = (q_time−1)/3`.
2. **Importance** = `round(100 × (0.35·fit + 0.25·pull + 0.25·when + 0.15·time))`. The range is 0–100.
   - Fit weighs most. A reel that matches the life you want matters more than one that was merely exciting. [J]
   - Pull and urgency come next. Time weighs least, because it limits the *size* of the plan rather than its importance.
3. **Intensity**:
   - If importance < 40 **or** the person has only 2 minutes a day → **light** (2 steps).
   - Else, if importance ≥ 70 **and** they have 20 minutes or more → **full** (5 steps).
   - Else → **steady** (3 steps).
4. **Area** = `q_area`.
5. **Time anchor** = `q_slot`. If "Wherever it fits", use the area default: body morning, mind evening, craft
   midday, home evening, people afternoon, play afternoon (same as `LocalPlanGenerator`).
6. **Step length cap** = the minutes from `q_time`. No step is longer than what they said they have.

Worked example: pull 4, fit 4, Mind, this week, 10 min, evening →
`100 × (0.35·0.75 + 0.25·0.75 + 0.25·0.667 + 0.15·0.333) = 66.7 → 67`, a **steady** plan with 3 steps of at
most 10 minutes in the evening. (This exact case is a unit test.)

Why these questions (evidence):
- `q_slot` turns a wish into an implementation intention ("in the evening I will …"), which is the
  strongest evidence-based lever found here: d = 0.65 [R][S]. Habit stacking, the practice of anchoring
  to an existing routine, is a special case of it (James Clear) [S].
- `q_time` scales the first behaviour down. Fogg's Tiny Habits says to make it small enough to do on a
  bad day [S].
- Six questions keep it fast. A Headspace teardown claims 38% drop-off with longer flows, but that
  source could not be verified [S].

---

## 4. Plan logic

### 4.1 Reel → steps
- **If** a model API key is set on the server **and** the person has AI model calls left today (30/day)
  → the AI model writes the plan from the caption, author and the person's note. It gets the area, size,
  anchor and minute cap. It never sees the video.
- **Else** → the deterministic fallback writes it. These are the same five templates as the app's
  `LocalPlanGenerator`, taking the first 2, 3 or 5:
  1. "Name the one thing to copy" (one-off, 5 min)
  2. "Do the smallest version" (habit, daily, 10 min)
  3. "Set up what it needs" (one-off, 15 min)
  4. "Go one size bigger" (habit, 3× a week, 25 min)
  5. "Look back and adjust" (habit, Sundays, 10 min)
- In both cases the server then:
  - caps every step at the person's daily minutes (at least 2),
  - makes sure at least one step is a habit,
  - gives habit steps the quiz anchor and one-off steps "anytime" (as the app does).
- The model's answer is checked against a schema. If anything is missing or out of range it is clamped.
  If it is unusable, the fallback is used. The person always gets a plan.

### 4.2 Steps → the day
Same rule as `DayPlanner`. Each step, in order, takes the **first free 15-minute slot at or after
the start of its anchor window**: morning 07:00, midday 11:30, afternoon 14:00, evening 18:00,
night 21:00, anytime 09:00. It never overlaps an earlier step or an existing habit. Past 23:30 it
falls back to the anchor start.

### 4.3 Step → habit
- A habit has a frequency: `daily`, `weekdays [1–7]` or `times_per_week n`.
- A day counts when the habit is checked on that local day (`log_date`). Unchecking deletes the log.
- **Forgiving streaks** (the app's `StreakEngine`):
  1. Today never counts against you while it is still today.
  2. A missed scheduled day is a **rest day**, not a failure.
  3. A run ends only after more missed scheduled days in a row than the habit forgives (1 for daily
     or weekdays, `7 − n` for n times a week).
  4. Show **momentum** (recent 14 days, weighted) and "showed up this month", **never a big zero**.
- Evidence: in Lally et al. (2010), habits took a median of about 66 days to become automatic (range
  18–254), and **missing a single day did not significantly set back** habit formation [R][S]. So a
  reset-to-zero streak punishes something that does not matter.

### 4.4 How the app responds

| Event | What the person sees |
|---|---|
| Reel saved | It appears on the sky map as a holding cloud with "Make it rain" under it. |
| Plan asked for without a pass | A warning haptic and the paywall. "Not now" keeps the reel saved as a cloud. |
| Plan written | The plan-ready haptic; the drops appear under the cloud. After the first plan ever, the plan-ready sheet. |
| Step done (focus sheet) | The step-done sheet: progress, the next step, do the next one now. |
| Step checked in Drift | The check fills, the count and bar move, a step-done haptic. The check that finishes the day plays the celebration instead. |
| Plan finished | The last step repeats daily and shows in Climate as a habit. |
| Missed day | Fog in Climate: nothing turns red, nothing resets to zero. |
| "Not today" | The step moves off today and comes back tomorrow. |
| Reel archived | It comes off the sky map. The days already done stay counted. |

---

## 5. Passes and the paywall

### 5.1 Benchmarks found (all [S], most [V])
- **Hard paywall vs freemium**: download-to-paid by day 35 was about 12.1% vs 2.2% in RevenueCat's 2025
  report. The 2026 report has 10.7% vs 2.1% (via Airbridge, Rocketship and RevenueCat's blog). Retention
  of yearly subscribers after a year is about equal (27% vs 28%). Hard-paywall apps earned more per install
  ($2.32 vs $0.27 at day 14).
- **Trials**: Adapty 2026 says 79% of trials are 1–3 days, but in Health & Fitness 55% run 4–7 days. Trial
  subscribers renew more than direct buyers (59.2% vs 37% at the first renewal). Summaries of RevenueCat
  2026 say 17–32-day trials convert at 42.5% vs 25.5% under 4 days.
- **Prices**: Health & Fitness medians were $4.99/week, $9.70/month and $39.99/year (RevenueCat 2025 data
  via Airbridge). The Adapty 2026 global medians are $7.48/week, $12.99/month and $38.42/year. Monthly plans
  are the most price-sensitive: conversion falls about 53% from a low to a mid price (Adapty).
- **Metered models**: AI apps commonly cap free uses because each use costs compute. Caps must be
  enforced on the server, or reinstalling resets them [S].
- **Comparables**: Opal (soft paywall, 7-day trial on yearly) [S]; Finch (soft paywall, 7-day trial; Adapty
  lists Plus around $39.99/yr, out of date possibly) [S]; Cal AI ($29.99/yr shown in a teardown,
  multi-step quiz onboarding, paywall experiments via Superwall) [S].

### 5.2 Three models compared

| Model | How it works | Pros | Cons | Evidence |
|---|---|---|---|---|
| **A. Hard paywall after onboarding** | Nothing works without a trial or subscription. | Highest download-to-paid (about 11–12% vs about 2%). Highest revenue per install. | Quiblee's value arrives over days (reels come in from other apps). Hard walls had about 70% higher refund rates in one analysis [S, unverified]. Fights the "calm, grown-up" brand. Needs the trial to cover the slow loop. | RevenueCat 2025/2026 [S][V] |
| **B. Metered: N free plans** | Capture is free forever. The first N planned reels are free. Then new reels are saved but wait for a plan. | The person feels the real loop with *their own* reels before paying. Protects AI cost. The waiting reels are a visible, honest reason to upgrade. Enforced on the server. | Lower conversion than a hard wall. Needs a clear counter. | Metered patterns [S]; server enforcement [S] |
| **C. Free capture, paid plans** | Capture and quiz are free. *Every* plan needs a pass. | Simple to explain. | The person never sees a plan for their own reel before paying, so the aha is only the onboarding example. Free users get almost nothing to come back to, which hurts retention and word of mouth. | [J] |

### 5.3 The model in the app: pay before plan

The owner's rule: "You can send the reels, but a plan cannot be generated from the reel until you
pay for a limited plan ... or an unlimited plan." This is model C from the table above, with two
passes instead of one. The downside noted for C (no plan of their own before paying) is softened by
the onboarding, which shows the person their own numbers and exactly what happens to one reel.

**Free (forever):** save as many reels as you like. They sit on the sky map as holding clouds. No
plans.

**Starter, shown as Drizzle:** 10 plans per calendar month, counted in UTC on both the phone and
the server (the count starts again on the 1st). **Unlimited, shown as Downpour:** a plan for every
reel. Both keep habits, widgets and reminders working. Only the shown names changed; the product
ids, the prices, the limits and the server rule are the approved ones.

**When the paywall appears:**
1. When the person asks for a plan on their own reel ("Make it rain" on the sky map, or on the plan
   screen) and the pass has no room.
2. When the server refuses a plan the phone thought was allowed (`402 plan_locked`).
3. From Settings ("See passes", or the pass row).

Never during onboarding, and never as a nag. It always has "Not now"; closing it keeps the reel
saved as a cloud. When a pass starts, waiting reels that already have their answers get their
plans, oldest first, until the pass runs out of room.

**The paywall**, top to bottom, on a dusk sky: an umbrella picture (a rainbow once Drizzle's month
is used up), then one frosted sheet with "Rain needs a pass.", a line that fits the reason it
opened ("Your reel is saved as a cloud. Saving reels is free: each one becomes a cloud. A pass
turns a cloud into a plan."), a Monthly/Yearly switch and the Drizzle and Downpour cards. The
picked card has a sun-yellow outline. Pinned at the bottom on a white bar: one sun-yellow button
("Start 7 days free" for yearly Downpour, otherwise "Start Drizzle" or "Start Downpour"), "Not
now", then the renewal terms, Restore, Terms and Privacy. No mascot. Every price comes from the
App Store through StoreKit; none is written in the code.

**Products and intended prices** (US; set in App Store Connect, not in code). **Approved by the
owner on 2026-12-19.**

| Product id | Pass (shown as) | Price | Trial | Why |
|---|---|---|---|---|
| `quiblee_starter_monthly` | Starter (Drizzle) | $3.99 / month | none | A low entry price for someone who saves a few reels a week; 10 plans covers about two a week. [J] |
| `quiblee_starter_yearly` | Starter (Drizzle) | $29.99 / year | none | About 37% below twelve months of the monthly price. [J] |
| `quiblee_unlimited_monthly` | Unlimited (Downpour) | $7.99 / month | none | Below the $9.70 Health & Fitness median, because monthly is the most price-sensitive plan [S]. |
| `quiblee_unlimited_yearly` | Unlimited (Downpour) | $39.99 / year | 7 days free | Matches the Health & Fitness median annual price ($39.99) and Adapty's global median ($38.42) [S]. 7 days matches the category norm [S]. |

No weekly plan and no lifetime purchase. Each AI-written plan costs roughly $0.02–$0.06 at the AI
model's listed $4/$20 per million tokens (my estimate of tokens, not measured).

**Not built:** a trial-ending reminder notification. The paywall does not promise one.

### 5.4 Locked states

| State | What the person sees | What happens on tap |
|---|---|---|
| **Saved reel without a plan** (`status: waiting`, or not answered yet) | On the sky map: a dimmed holding cloud with "Make it rain" under it. Its plan screen says it has no plan yet. | With room on the pass: the quiz. Without: the paywall. |
| **Drizzle, month used** | Settings: "Drizzle is on" with "0 plans left this month". | The paywall, worded for the monthly limit. The count starts again on the 1st. |
| **Pass ended** | Existing plans and habits keep working. New plans are locked again. | Nothing is taken away. [J] |

**Server enforcement** (done): the `plans` insert trigger refuses a plan without an active pass, or
past Starter's 10 this month, with `plan_locked:no_pass` or `plan_locked:monthly_limit`.
`generate-plan` answers `402 plan_locked` with the reason and the reel, now `waiting`.
`entitlements` are written only after StoreKit JWS verification.

---

## 6. Widgets, haptics and Climate

### 6.1 Widgets (WidgetKit, iOS 17)

Three widgets. The full description is `docs/WIDGETS.md`.

| Widget | Family | Shows | Interaction |
|---|---|---|---|
| **Next step** | `systemSmall` | On a frosted panel over a sky: the reel's name, the next step, its minutes, a check button. Sun-yellow check when the day is done. | Check-off on the widget (App Intent). |
| **Today's chain** | `systemMedium` | The most important reel with an open step today: its node and up to three steps as a chain, and "2/5 today". | Each step node checks off. |
| **Lock Screen** | `accessoryRectangular`, `accessoryCircular`, `accessoryInline` | The next step and the day count; a gauge of today's progress; "Next: ...". | Tap opens the app. |

The sky behind the two Home Screen widgets is the rain tone while a step is due and clear
otherwise. Widgets read only the App Group snapshot, never the network, and are free on every tier.
Settings has a "Widgets" page that explains them with samples built from the person's real day.

### 6.2 Haptics

One vocabulary, so each feel means one thing (`docs/HAPTICS.md`): navigate, select, reel landed,
plan ready, step done, celebrate (a whole plan or a whole day done, instead of step done), warning
(a refused link or a locked plan), timer minute (each full minute of the focus timer), node picked
up and node dropped. One haptic per action. Settings can turn them off.

### 6.3 Climate

Climate (the progress screen) shows the last seven days using only real numbers: one small sky per
day (clear for a day with a step done, rain for today while drops are due, fog for a day with no
record); drops done, minutes and clouds saved in the last 7 days; "Saved versus done" (their own
estimate of how often they act on a reel, shown only if they answered, and labelled as their
estimate, next to the share of this week's saved reels with at least one finished step); and the
habits. A foggy day resets nothing. With no data it says so instead of showing zeros dressed up as
results.

---

## 7. How a reel is understood without watching it (research summary)

**Reliable:**
- The share sheet hands the extension a **URL** and/or **text containing a URL**. It never hands over
  the video. The app's `ReelURLParser` already handles "text with a link inside". [J, standard iOS behaviour]
- **YouTube oEmbed** (`youtube.com/oembed?url=…&format=json`) returns `title`, `author_name` and
  `thumbnail_url` with no key [S]. It has been reported to send JSON labelled text/html, so the code parses
  it regardless [S]. Shorts URLs are canonicalised to `/shorts/<id>`. I could not confirm whether oEmbed
  accepts Shorts URLs directly; if not, use `watch?v=<id>`.
- **TikTok oEmbed** (`tiktok.com/oembed?url=…`) is public and documented, and returns a title (the
  caption), author and thumbnail [S].

**Best effort:**
- **Instagram**: Meta's docs say `instagram_oembed` needs an app or client access token, and App Review
  for "Meta oEmbed Read" [S]. A Meta developer blog post dated 2026-06-15 says tokenless access is now
  available [S]. Both are snippet-only and conflict. The code uses Meta oEmbed **only when
  `META_OEMBED_TOKEN` is set**. Otherwise it relies on the person's note.
- **What Instagram hands the extension**: unconfirmed. One developer report says an extension with a
  `public.url` rule did not appear for Instagram, and that `NSExtensionActivationSupportsWebURLWithMaxCount`
  fixed it [S]. **This must be tested on a device**, logging `inputItems` for Instagram, TikTok and YouTube.
- **TikTok short links** (`vm.`/`vt.tiktok.com`, `tiktok.com/t/…`) do not contain the video id. The server
  follows the redirect by hand to get it [S].
- **Open Graph fallback**: not done on the server, because fetching Instagram HTML is scraping (below)
  and is often behind a login. On the device, `LPMetadataProvider` (LinkPresentation) can fetch a title
  and image as a best-effort fallback. [J]
- **The person's note** is always the last fallback, and the most honest one: it says what *they* saw.

**Legal limits:**
- Do **not** download or store videos. Instagram's terms forbid collecting information in an automated
  way without permission [S]. Meta's Graph API (oEmbed) is the sanctioned route [S]. A court found that
  scraping public Facebook/Instagram data while logged out did not breach Meta's terms (Meta v. Bright
  Data, via a secondary source) [S], but that is not a licence to download. I could not reach YouTube's
  terms in this session.
- Store only the link, the metadata oEmbed returns, and the person's note. Show thumbnails from the
  platform's own URL. [J]

---

## 8. Risks and open questions for the owner

1. **Prices are approved (2026-12-19), but untested.** They come from benchmarks, not from our users.
   After launch, test Starter's monthly count (10) and the yearly discount after launch.
2. **Instagram metadata**: decide whether to apply for Meta oEmbed access, or test the 2026 tokenless
   route. Without either, Instagram plans rely on the person's note, which is weaker.
3. **Share-sheet behaviour** from each app must be tested on a device before the share-extension code is final.
4. **AI cost**: the AI model at low effort, 30 calls per user per day cap. Watch real token use. The
   per-plan estimate is not measured.
5. **Model output quality**: plans written from a caption can be generic. The note field matters. Build a
   small evaluation set of 30 real captions before launch.
6. **StoreKit verification** is unverified against a real sandbox transaction. The Apple root fingerprint
   must be set from Apple's site. There is no revocation or refund handling until App Store Server
   Notifications v2 is added.
7. **Anonymous accounts** can be lost if the app is deleted before Sign in with Apple is linked. A
   paid pass belongs to the Apple ID and comes back with Restore, but reels and plans do not.
8. **Health claims**: plans in the Body area must stay non-medical (enforced in the prompt; review needed).
9. **Data**: only links, captions and notes are stored. Erasing in Settings deletes the auth user, which
   cascades every table. The App Privacy answers still have to be entered in App Store Connect.

---

## 9. Sources

All were accessed through **web search snippets only**. WebFetch failed for every page tried, because the
proxy does not resolve them.

| # | Title | URL | Access | Used for |
|---|---|---|---|---|
| 1 | cal ai onboarding paywall analysis (ScreensDesign) | https://screensdesign.com/articles/cal-ai-onboarding-paywall-analysis/ | snippet (fetch blocked) | Cal AI flow, $29.99/yr |
| 2 | How Cal AI scaled paywall experimentation (Superwall) | https://superwall.com/case-studies/cal-ai | snippet | Cal AI paywall tests |
| 3 | Cal AI web funnel (Web2Wave) | https://resources.web2wave.com/calai/ | snippet | Web quiz funnel |
| 4 | Back to the RevenueCat homepage (State of Subscription Apps 2025) | https://revenuecat.com/state-of-subscription-apps-2025 | snippet (fetch blocked) | Hard vs freemium |
| 5 | subscription app trends benchmarks 2026 (RevenueCat blog) | https://revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026 | snippet (fetch blocked) | 2026 conversion |
| 6 | Hard Paywall vs Freemium in 2026: What 75K Apps Reveal (Airbridge) | https://www.airbridge.io/en/blog/hard-paywall-vs-freemium-2026 | snippet | Conversion, refunds |
| 7 | RevenueCat State of Subscription Apps 2025 summary (Rocketship) | https://www.rocketshiphq.com/revenuecat-state-of-subscription-apps-2025-summary/ | snippet | Conversion |
| 8 | Subscription App Pricing by Category: 2026 Benchmarks (Airbridge) | https://www.airbridge.io/en/blog/subscription-app-pricing-by-category-2026-benchmark | snippet | H&F price medians |
| 9 | State of in-app subscriptions 2026 (Adapty) | https://adapty.io/state-of-in-app-subscriptions-2026 | snippet | Global medians, trials |
| 10 | Adapty State of In-App Subscriptions 2026 summary (Rocketship) | https://www.rocketshiphq.com/adapty-subscription-app-benchmark-2025-summary/ | snippet | Trial length, day-0 trials |
| 11 | opal onboarding paywall analysis (ScreensDesign) | https://screensdesign.com/articles/opal-onboarding-paywall-analysis/ | snippet | Opal paywall timing |
| 12 | Opal paywall (Adapty paywall library) | https://adapty.io/paywall-library/opal-screen-time-for-focus/ | snippet | Opal prices |
| 13 | How Duolingo A/B tested delayed sign-ups (Taplytics) | https://taplytics.com/blog/duolingo-ab-test-onboarding | snippet | Delayed sign-up |
| 14 | The tenets of A/B testing from Duolingo's master growth hacker (First Round Review) | https://review.firstround.com/the-tenets-of-a-b-testing-from-duolingos-master-growth-hacker | snippet | +20% DAU |
| 15 | Free trial reminders (Superwall) | https://superwall.com/features/free-trial-reminders | snippet | Trial reminders |
| 16 | How Rizz App boosted onboarding conversion (Superwall) | https://superwall.com/case-studies/rizz-god | snippet | Trial toggle +10% |
| 17 | paywall placement (RevenueCat blog) | https://revenuecat.com/blog/growth/paywall-placement/ | snippet | Test placement |
| 18 | the long onboarding: a study of 1,460 flows (Mobbin) | https://mobbin.com/blog/the-long-onboarding-a-study-of-1-460-flows | snippet | 25 screens avg, 71% no questions |
| 19 | Headspace: user onboarding personalization (Tear Them Down) | https://tearthemdown.substack.com/p/headspace | snippet | Headspace aha |
| 20 | Free trial paywall examples in meditation apps (DEV) | https://dev.to/paywallpro/free-trial-paywall-examples-in-meditation-apps-1f5g | snippet | Headspace trial |
| 21 | Finch app onboarding design (ScreensDesign) | https://screensdesign.com/articles/finch-app-onboarding-design/ | snippet | Finch flow |
| 22 | App Showcase: Finch (ScreensDesign) | https://screensdesign.com/showcase/finch-self-care-pet | snippet | 40 steps, soft paywall |
| 23 | Improving our iOS Share Extension Installation Guide (Buffer) | https://buffer.com/resources/improving-our-ios-share-extension-installation-guide/amp | snippet | Share-ext teaching |
| 24 | Apple HIG: Onboarding | https://developer.apple.com/design/human-interface-guidelines/onboarding | snippet | Fast, optional, findable later |
| 25 | Push opt-in guides (Bubble 2026; Batch; Braze) | https://bubble.io/blog/push-notification-opt-in/ | snippet | Ask-once, priming |
| 26 | TikTok for Developers: Embed videos | https://developers.tiktok.com/doc/embed-videos | snippet (fetch blocked) | TikTok oEmbed |
| 27 | Embed an Instagram Post (Meta) | https://developers.facebook.com/docs/instagram-platform/oembed | snippet (fetch blocked) | Token requirement |
| 28 | Tokenless access to Meta oEmbed APIs (Meta blog, 2026-06-15) | https://developers.facebook.com/blog/post/2026/06/15/tokenless-access-to-meta-oembed-apis/ | snippet (fetch blocked) | Tokenless claim |
| 29 | oEmbed spec | https://oembed.com/ | snippet | Request format |
| 30 | YouTube oEmbed example (iamcal/oembed issue 506) | https://github.com/iamcal/oembed/issues/506 | snippet | Response fields |
| 31 | Drupal issue 3186415 (YouTube JSON as text/html) | https://www.drupal.org/project/drupal/issues/3186415 | snippet | Content-type quirk |
| 32 | Short links to real post URL (SociaVault) | https://sociavault.com/blog/short-links-to-real-post-url | snippet | TikTok short links |
| 33 | iOS share extension / Instagram activation (developer Q&A) | https://coderapp.vercel.app/answer/79290727 | snippet | Instagram share quirk |
| 34 | Help Center: Instagram terms | https://help.instagram.com/581066165581870 | snippet | No automated collection |
| 35 | California court Meta ruling (Zyte) | https://www.zyte.com/blog/california-court-meta-ruling/ | snippet | Bright Data ruling |
| 36 | Implementation intentions and goal achievement: a meta-analysis (Gollwitzer & Sheeran 2006, Konstanz repository) | https://www.socmot.uni-konstanz.de/publications/implementation-intentions-and-goal-achievement-meta-analysis-effects-and-processes | snippet | d = 0.65 |
| 37 | How long does it take to form a habit? (UCL, Lally et al.) | https://www.ucl.ac.uk/news/2009/aug/how-long-does-it-take-form-habit | snippet | 66 days; missed day OK |
| 38 | Missing a single day didn't set back habit forming (ScienceBlog) | https://scienceblog.com/missing-a-single-day-didnt-significantly-set-back-the-forming-of-a-new-habit-in-a-ucl-study-which-found-new-daily-habits-took-an-average-of-66-days-to-become-automatic/ | snippet | Missed-day finding |
| 39 | Tiny Habits recipe card (Sheffield Hallam, Fogg method) | https://www.shu.ac.uk/-/media/home/disabled-student-support/peers-support-2026/resources/tiny-habits-recipe-card.docx | snippet | Anchor, tiny, celebrate |
| 40 | Habit stacking (James Clear) | https://jamesclear.com/habit-stacking | snippet | Habit stacking |
| 41 | Metered paywall / what is paywall (Mobile Action; Pugpig) | https://www.mobileaction.co/glossary/what-is-paywall/ | snippet | Metered AI caps; server-side |

**Could not reach / not found:**
- Mobbin itself. Only its blog was seen, as a snippet.
- Any Mobbin, PageFlows or Refero flow pages.
- Usable teardowns of Flighty, Tiimo, Structured, Notion, Tote or memry.
- A Pocket or Mymind share-sheet tutorial.
- YouTube's Terms of Service.
- The full RevenueCat and Adapty PDFs.
- Every primary developer doc page (oEmbed, Meta). Those were seen only as snippets.
