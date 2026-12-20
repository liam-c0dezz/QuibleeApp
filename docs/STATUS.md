# Status: what is checked, what is not, what you need to do

Last updated 2026-12-18. Read this before opening Xcode.

## The one thing to know

**The app has never been compiled or run.** It was written in a Linux container, and SwiftUI does
not build on Linux; it needs a Mac with Xcode. **The first Xcode build on a Mac will show type
errors to fix.** That is normal for code written this way; fixing them is the first job.

Only three things have actually been run:

1. A **syntax-only parse** of the Swift files (`scripts/check-swift.sh`). It catches typos and brace
   errors, not types.
2. The **QuibleeCore tests** (`scripts/test-core.sh`): **53 passing.**
3. The **server function tests** (`deno test` in `supabase/functions`): **27 passing.**

Two more things to hold in mind:

- **Plan generation needs `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets in Supabase for real plans.** Without the
  key (or without a server at all) plans are written from built-in templates. They work, but they
  are generic: "Name the one thing to copy", "Do the smallest version", and so on.
- **The pass prices were approved by the owner on 2026-12-19** (see "Decisions" below).

A **working web preview of the approved design** is in `preview-app/` (open `index.html` in a
browser). It shows the look and the flow. It is not the iOS app and proves nothing about the Swift
code.

## What the app is now

- **Home is a mind map.** "Reels you send" on the left; each reel is a node joined by a wire; each
  plan's steps are a chain of nodes to the right of its reel. A reel without a plan has a pulsing
  locked node. No mascot on the map.
- **Onboarding: 15 screens**, qualifying the person with four questions, with **no skip and no
  paywall inside it**. It ends with "Open Quiblee".
- **"Send your first reel" pop-up:** over the empty map, with no close button, no "Later" and no
  tap-outside dismissal. It stays until the first reel exists.
- **Pay before plan:** saving reels is free; asking for a plan without a pass opens the paywall,
  which can be closed with "Not now" (the reel stays saved and locked).
- **Passes:** Starter (10 plans a calendar month) and Unlimited (no cap), each monthly or yearly:
  four product ids in `QuibleeCore/Sources/QuibleeCore/ProductCatalog.swift`.
- **The deeper flow after a reel:** the quiz, the "writing your plan" moment, the plan-ready sheet
  (with the daily nudge switch), the plan screen, the step focus sheet (a real timer, "Make it
  smaller", "Not today", the original reel), the step-done sheet (with the next step), Today,
  Progress (the onboarding estimate next to real numbers, habits) and Settings.
- **Mascot:** whole-image poses (six pictures for eight pose names), no moving limbs. He appears in
  onboarding, the pop-ups and the "writing your plan" moment only, and is always drawn on top.
- **Three widgets:** Next step, Today's chain, Lock Screen (`docs/WIDGETS.md`).
- **Haptics vocabulary:** navigate, select, reel landed, plan ready, step done, celebrate, warning,
  timer minute, node picked up, node dropped (`docs/HAPTICS.md`).

## What was checked, and how

| Part | Check | Result |
|---|---|---|
| Every Swift file | Syntax-only parse with the Swift compiler (`scripts/check-swift.sh`) | Clean. Typos and braces only, not types. |
| Shared logic (`QuibleeCore`) | Real build and unit tests on Linux | 53 tests pass: link parsing, dates, quiz scoring, day planning, streaks, the on-device plan writer, the share inbox, passes and the monthly allowance, the onboarding estimate, week progress, smaller and postponed steps. |
| Server functions (`supabase/functions`) | `deno test --allow-env tests/` | 27 tests pass. Never deployed; no real AI model call was made. |

Nothing else has been run. The database migrations (`supabase/migrations/0001_init.sql`,
`0002_passes.sql`) have not been applied to a real Supabase project, and the Supabase client in
`Quiblee/Services/` has never talked to one.

## Not verified

- Any SwiftUI screen, animation, haptic, widget or the share extension on a device or simulator.
- Types. Every SwiftUI file is syntax-checked only.
- How the mascot poses look at each size and how his moves feel.
- The map's performance with many reels and steps.
- The XcodeGen project file (`project.yml`) has never generated a project.
- Purchases: StoreKit code and the server-side check have not seen a real or sandbox purchase.
- What Instagram, TikTok and YouTube actually hand the share extension. This is the single most
  important device test.
- Widgets reading the App Group file on a device.

## Decisions

1. **Pay before plan: the owner's rule.** "You can send the reels, but a plan cannot be generated
   from the reel until you pay for a limited plan ... or an unlimited plan." Built that way.
2. **Prices: approved by the owner on 2026-12-19.** Starter $3.99 a month or $29.99 a year; Unlimited $7.99 a
   month or $39.99 a year with a 7-day free trial on the yearly. They are set in App Store Connect,
   never in code; the app shows whatever StoreKit returns. They still have to be entered there.
3. **Design: approved.** Black, white and gray gradients, one gray-blue, no other colour. The
   reference is `preview-app/`.
4. **Still open: Instagram captions.** Apply for Meta's oEmbed access, or accept that Instagram
   plans lean on the person's own note.
5. **Still open: Terms and Privacy pages.** The app links to `https://quiblee.app/terms` and
   `/privacy`. They must exist before App Review.

## The owner's remaining steps, in order

1. **Build in Xcode.** On a Mac: install XcodeGen, run it, open the project (`README.md` section 7),
   set your team, and fix the type errors the first build shows.
2. **Device share test.** On a real iPhone, share a reel from Instagram, TikTok and YouTube and
   check that Quiblee appears in the share sheet and receives the link.
3. **App Group.** Register `group.app.quiblee` (or your own name) for the app, the share extension
   and the widgets in the Apple Developer portal, and match it in `project.yml` and
   `InboxQueue.swift`. Without it, shared reels and widgets see nothing.
4. **App Store Connect products.** Create the four subscriptions in one group, with exactly these
   ids: `quiblee_starter_monthly`, `quiblee_starter_yearly`, `quiblee_unlimited_monthly`,
   `quiblee_unlimited_yearly`. Add the 7-day free trial as an introductory offer on
   `quiblee_unlimited_yearly`. Test purchase, restore and expiry with a sandbox account.
5. **Server (for real plans).** Create the Supabase project, apply both migrations, deploy the four
   functions, set the `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets, and add `Quiblee/Resources/Supabase.plist`
   (`supabase/README.md`).
6. **Live privacy and terms pages** at the two links the app opens. Drafts are in `docs/legal/`.
7. **Original mascot artwork.** Replace the six pose images in
   `Quiblee/DesignSystem/Mascot/Mascot.xcassets` (QuibProud, QuibShy, QuibWave, QuibCheer,
   QuibThink, QuibPoint) with full-resolution cuts from the original file, same names. Do the same
   for the app icon.
8. **TestFlight** with a few people before submitting for review.

## Known gaps

- **"Bring them back" for postponed steps is not built.** Today counts steps moved to tomorrow, but
  AppState has no action yet to move them back to today, so the button from the preview is missing.
- Icons are Heroicons (24px solid) only, stored as path data and drawn by `QIcon`. No SF Symbols. The
  licence notice is in `docs/THIRD_PARTY.md` and must ship with the app.
- Some names in the code are left over from an earlier design (for example the card component is
  `QSlab`, its light tone is `.bone`). They work; renaming them is tidying, not a fix.
- Sign in with Apple is not built. Until it is, deleting the app loses the anonymous account and its
  server data.
- Refunds and cancellations are not handled server-side yet (needs App Store Server Notifications).
- No Live Activity. No trial-ending reminder; the paywall does not promise one.
- "Erase everything" in Settings deletes the server account through the `delete-account` function
  and then clears the phone. It has not been run against a real Supabase project.
- No UI tests. Only the shared logic and the server functions have unit tests, so overall test
  coverage is well under 80%.
