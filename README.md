# Quiblee for iOS

Quiblee turns a saved reel into something you actually do. You send a reel to Quiblee and it lands
on your map. When you want a plan for it, you answer six quick questions about how much it matters,
and Quiblee writes a few small steps, places them in your day, and turns the last one into a habit.
Saving reels is free. Writing a plan needs a pass (Starter or Unlimited).

This file explains the whole thing in plain logic. The deeper documents are:

| File | What it holds |
|---|---|
| `docs/STATUS.md` | What was checked, what was not, and the steps only the owner can do |
| `docs/PRODUCT.md` | Onboarding plan and reasoning, the quiz, plan rules, passes, widgets, risks, sources |
| `docs/DESIGN.md` | The look, the mascot, motion, haptics, the "looks vibe-coded" ban list |
| `docs/HAPTICS.md` | The haptic vocabulary: which feel means what |
| `docs/WIDGETS.md` | The three widgets and the data they read |
| `docs/API_CONTRACT.md` | The exact JSON the app and the backend exchange |
| `docs/APP_STORE.md` | Listing text, privacy answers, review notes, App Store Connect products |
| `docs/THIRD_PARTY.md` | The icon library's licence notice, which must ship with the app |
| `supabase/README.md` | Backend setup, step by step |

## Read this first

- **The app has never been compiled or run.** It was written on Linux, and SwiftUI only builds on a
  Mac with Xcode. The first Xcode build will show type errors; fixing them is the first job.
- What has been run: a **syntax-only parse** of every Swift file (it finds typos and missing braces,
  not type errors), the **QuibleeCore tests (53 passing)** and the **server function tests
  (27 passing)**.
- **Real plans need `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets in Supabase.** Without it, and without a server at
  all, plans come from built-in templates: they work, but they are generic.
- **The pass prices were approved by the owner on 2026-12-19.** Starter $3.99 a month or $29.99 a year, Unlimited
  $7.99 a month or $39.99 a year with a 7-day free trial on the yearly. They still have to be entered
  in App Store Connect. The app never shows a price from its own code; it shows what the App Store returns.
- A working web preview of the approved design is in `preview-app/` (open `index.html` in a
  browser). It shows the look and the flow. It is not the iOS app.

The owner's remaining steps are listed in `docs/STATUS.md`.

## 1. How it works, in basic logic

1. **A reel comes in.** In Instagram, TikTok or YouTube you tap Share and pick Quiblee, or you paste a
   link in the app with "Add a reel". It is saved at once, for free, and lands on your map as a node.
2. **You ask for a plan.** Tapping a reel without a plan shows it locked: "This reel is saved on your
   map, but it has no plan yet." and "Unlock the plan".
3. **No pass, no plan.** If you have no pass (or a Starter pass that has used its 10 plans this
   month), the paywall opens. You can close it with "Not now"; the reel stays saved and locked.
4. **Six questions.** With a pass, you answer six one-tap questions: how much it pulls you, how well
   it fits the life you want, which area of life, how soon, how many minutes a day, and when in the
   day. An importance number from 0 to 100 counts up and down as you answer.
5. **A score decides the size.** Low importance or "2 minutes a day" gives a 2-step plan. Middle gives
   3 steps. High importance with real time gives 5 steps.
6. **The plan is written and placed.** Quib thinks for a moment ("writing your plan"), then the
   plan-ready sheet shows the first step and offers a daily nudge. Each step gets a time in the part
   of the day you chose and never overlaps another step.
7. **You do one step.** Tapping a step opens its focus sheet: a real timer for the step's minutes,
   "Make it smaller" (a one- or two-minute version), "Not today" (moves it to tomorrow), and a link
   to the original reel. "Done" opens the step-done sheet with the next step.
8. **The last step becomes a habit.** When a plan's other steps are done, its repeating step shows
   in Progress with "Did it today". Streaks are forgiving: one missed day does not reset you.

### The screens

- **Home: the map.** A mind map. "Reels you send" on the left, each reel as a node joined to it by a
  wire, and each plan's steps as a chain of nodes to the right of its reel. Finished wires carry
  moving dashes; a reel with no plan has a pulsing locked node after it. Buttons for Today,
  Progress, zoom, Settings, and "Add a reel". No mascot.
- **Send your first reel.** Until the first reel exists, a pop-up sits over the empty map. It has no
  close button and no "Later"; it goes away when the first reel is saved.
- **Plan (one reel).** Area and importance, the reel tile and name, the steps as cards (tap one to
  focus on it), "Keep it as a habit", "See it in my day", open the original reel, archive.
- **Today.** The date, "2/5" with a filling bar, today's steps to check off quickly. Steps moved to
  tomorrow are hidden and counted.
- **Progress.** The day streak, steps done, minutes and reels saved in the last 7 days, "Saved versus
  done" (your own onboarding estimate next to the real number), a bar per day, and your habits.
- **Settings.** Name, daily nudge, haptics, your pass ("Unlimited is on", "Starter is on · n plans
  left this month" or "See plans"), Progress, Widgets, Acknowledgements, manage subscription,
  restore purchases, privacy, terms, and "Erase everything and start over".

Quib, the mascot, appears in onboarding, in the pop-ups (first reel, paywall, plan ready, step
done) and in the short "writing your plan" moment. He is not on the map, Today, the plan screen,
Progress or Settings. Life areas are called **areas**: Body, Mind, Craft, Home, People, Play.

## 2. Quiblee cannot watch reels: how a reel is understood

The iOS share sheet only passes **a link** (sometimes with some text). It never hands over the video.
So Quiblee works from three things, in this order:

1. **The link itself**: which platform, and the video's id. This always works.
2. **The public caption and thumbnail address**: YouTube and TikTok publish these for any link (a
   standard called oEmbed). Instagram only does with a Meta developer token.
3. **Your own note**: the few words you add when saving. This is the most reliable signal, because it
   says what *you* saw in the reel.

Quiblee does not download, store or show videos. In the app a reel is a plain gray tile with a play
mark. A plan written from only a link (no caption, no note) will be generic, which is why saving asks
for a line about the reel.

## 3. Onboarding

Fifteen screens, about a minute, no account, **no skip and no paywall inside it**. It qualifies the
person with four questions about how they save reels, shows them their own number back, explains
what Quiblee does with one reel, asks for one small commitment (an area and a time of day), and ends
on the first real action: send a reel. The reasoning for each stage is in `docs/PRODUCT.md`,
"Onboarding plan and reasoning".

## 4. Passes: what is free, what is paid

- **Free:** save as many reels as you like. They sit on your map. No plans.
- **Starter:** 10 plans per calendar month (counted in UTC, the same on the phone and the server).
- **Unlimited:** a plan for every reel.
- Both are monthly or yearly subscriptions. Four App Store product ids, from
  `QuibleeCore/Sources/QuibleeCore/ProductCatalog.swift`:

| Product id | Pass | Price (approved 2026-12-19) |
|---|---|---|
| `quiblee_starter_monthly` | Starter | $3.99 a month |
| `quiblee_starter_yearly` | Starter | $29.99 a year |
| `quiblee_unlimited_monthly` | Unlimited | $7.99 a month |
| `quiblee_unlimited_yearly` | Unlimited | $39.99 a year, 7-day free trial |

The paywall opens only at the moment a person asks for a plan on their own reel (and from Settings).
It can be closed with "Not now"; nothing is lost. When a pass starts, waiting reels that already have
their answers get their plans. The rule is enforced on the server as well as on the phone.

## 5. Haptics and widgets

**Haptics** (written, not yet felt on a device): one place plays them all (`QHaptics`), with a small
vocabulary so each feel means one thing: navigate, select, reel landed, plan ready, step done,
celebrate (a whole plan or day done), warning (a refused link or a locked plan), timer minute, node
picked up and node dropped. Settings can turn them off. Details in `docs/HAPTICS.md`.

**Widgets** (written, need a device): **Next step** (small, with a check button), **Today's chain**
(medium, the same nodes as the map) and **Lock Screen** (rectangular, circular, inline). They read
the app's saved file through the App Group, never the network. Details in `docs/WIDGETS.md`.
Settings has a "Widgets" page that explains them with samples.

## 6. Backend

Supabase only: one Postgres database and four server functions (TypeScript).

- **Tables:** `profiles`, `areas`, `reels`, `plans`, `plan_steps`, `habit_logs`, `entitlements`,
  `usage_counters`. Every row belongs to one user, and the database refuses to show anyone another
  person's rows.
- **Functions:** save a reel, write a plan, verify a purchase, delete the account.
- **Plan writing:** with the `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets set, the AI model writes the steps from the
  caption, your note and your answers (at most 30 calls per person per day). Without it, the server
  uses templates. The pass check runs before either.
- **The app runs without a server.** Until `Supabase.plist` is added, everything stays on the phone
  and the phone applies the same pass rule.

Setup is in `supabase/README.md`. Secrets are set in Supabase and are never in the app or this
repository.

## 7. Running it

You need a Mac with Xcode 16 or newer.

```bash
brew install xcodegen
```

```bash
xcodegen
```

Then open `Quiblee.xcodeproj`, and before the first run:

1. In `project.yml`, set `DEVELOPMENT_TEAM` and change the bundle ids (`app.quiblee.ios`, `.share`,
   `.widgets`) and the App Group (`group.app.quiblee`) to ones you own. The App Group name also appears
   in `QuibleeCore/Sources/QuibleeCore/InboxQueue.swift`. Run `xcodegen` again.
2. To use Supabase, copy `Quiblee/Resources/Supabase.example.plist` to `Supabase.plist` and fill in
   your project URL and anon key. Leave it out to run fully on the phone.
3. To test purchases, create the four products above in App Store Connect (or a StoreKit
   configuration file).
4. Build, and work through the type errors.

The shared logic and the server logic can be tested without a Mac:

```bash
bash scripts/test-core.sh
```

```bash
cd supabase/functions && deno test --allow-env tests/
```

## 8. How the code is laid out

```
QuibleeCore/        Pure logic with tests: models, link parsing, quiz scoring, day planner,
                    streaks, passes and allowance, onboarding estimate, week progress,
                    the on-device plan writer, the saved-state file
Quiblee/App/        App entry, the single app state, the root view
Quiblee/DesignSystem/  Colours and gradients, type, spacing, icons, motion, haptics,
                       components, the mascot
Quiblee/Features/   Onboarding, Home (the map), Capture, Quiz, Plan, Focus (step focus and
                    pop-ups), Today, Progress, Paywall, Settings
Quiblee/Services/   Supabase client, purchases, reminders
QuibleeShare/       The share-sheet extension
QuibleeWidgets/     Home and Lock Screen widgets
supabase/           Database migrations and server functions
preview-app/        Web preview of the approved design (not part of the iOS build)
scripts/            Syntax check, core tests, icon generator
```
