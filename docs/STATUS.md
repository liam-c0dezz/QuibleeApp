# Status: what is checked, what is not, what you need to do

Last updated 2026-12-27, after the weather redesign. Read this before opening Xcode.

## The one thing to know

**The app has never been compiled or run.** It was written in a Linux container, and SwiftUI does
not build on Linux; it needs a Mac with Xcode. **The first Xcode build on a Mac will show type
errors to fix.** That is normal for code written this way; fixing them is the first job.

**The weather redesign (2026-12-27) has not been compiled or run either.** It replaced the look of
every screen, renamed things on screen and added picture assets. The only check it passed is the
syntax-only parse below. That check does not know SwiftUI, so it cannot catch a misspelt name, a
wrong argument label, a missing image or a type error. Nobody has seen the new design on a screen:
not the colours, not the contrast, not the layout, not the motion.

Only three things have ever been run:

1. A **syntax-only parse** of the Swift files (`scripts/check-swift.sh`). It catches typos and brace
   errors, not names or types. Run again after the redesign: clean.
2. The **QuibleeCore tests** (`scripts/test-core.sh`): **53 passing** when last run, before the
   redesign. The redesign did not change QuibleeCore.
3. The **server function tests** (`deno test` in `supabase/functions`): **27 passing** when last
   run, before the redesign. The redesign did not change the server.

Two more things to hold in mind:

- **Plan generation needs `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets in Supabase for real plans.** Without the
  key (or without a server at all) plans are written from built-in templates. They work, but they
  are generic: "Name the one thing to copy", "Do the smallest version", and so on.
- **The pass prices were approved by the owner on 2026-12-19** (see "Decisions" below).

`preview-app/` is a web preview of the **earlier dark design**. It is out of date. The weather
design was worked out in a separate web prototype that is not in this repository; it proves
nothing about the Swift code.

## What the app is now

- **A light weather design, light-mode only.** Every screen sits on a sky (nine skies in `QSky`).
  Text is one ink blue on frosted white cards. Sun yellow marks progress, done and the one offer
  button; sky blue marks a selection; the main button is ink.
- **Weather words on screen.** A saved reel is a cloud, a plan is rain, a step is a drop. Home is
  a sky map, Today is called Drift, Progress is called Climate. The code keeps the old type names
  (`TodayView`, `ProgressScreen`, `MindMap...`).
- **Quib is a cloud.** He leads onboarding and visits the sky map for a few seconds after something
  happens. He is not permanently on any screen.
- **Illustrations are pictures, never drawn in code:** Fluent Emoji 3D images (Microsoft, MIT)
  through `QArtView`, and the app's own cloud pictures. Icons are Heroicons (MIT). The app icon is
  Quib on a blue sky.
- **Onboarding: ten slides**, each on its own sky, four questions, **no skip and no paywall inside
  it**. It ends with sending the first reel.
- **"Send your first reel" pop-up:** over the empty sky, with no close button, no "Later" and no
  tap-outside dismissal. It stays until the first reel exists.
- **Pay before plan:** saving reels is free; asking for a plan without a pass opens the paywall,
  which can be closed with "Not now" (the reel stays saved as a cloud).
- **Passes:** Starter (10 plans a calendar month) is shown as **Drizzle** and Unlimited (no cap) as
  **Downpour**, each monthly or yearly. Only the shown names changed: the four product ids in
  `QuibleeCore/Sources/QuibleeCore/ProductCatalog.swift`, the prices and the limits are the same.
- **The deeper flow after a reel:** the quiz, the "writing your plan" moment on a rain sky, the
  plan-ready sheet (with the daily nudge switch), the plan screen, the step focus sheet (a real
  timer, "Make it smaller", "Not today", the original reel), the step-done sheet, Drift, Climate
  and Settings.
- **Three widgets:** Next step, Today's chain, Lock Screen (`docs/WIDGETS.md`). The Home Screen
  ones show a frosted panel on a sky.
- **Haptics vocabulary:** navigate, select, reel landed, plan ready, step done, celebrate, warning,
  timer minute, node picked up, node dropped (`docs/HAPTICS.md`).

## What was checked, and how

| Part | Check | Result |
|---|---|---|
| Every Swift file | Syntax-only parse with the Swift compiler (`scripts/check-swift.sh`) | Clean after the redesign (2026-12-27). Typos and braces only, not names or types. |
| Shared logic (`QuibleeCore`) | Real build and unit tests on Linux, last run before the redesign | 53 tests pass: link parsing, dates, quiz scoring, day planning, streaks, the on-device plan writer, the share inbox, passes and the monthly allowance, the onboarding estimate, week progress, smaller and postponed steps. |
| Server functions (`supabase/functions`) | `deno test --allow-env tests/`, last run before the redesign | 27 tests pass. Never deployed; no real AI model call was made. |

Nothing else has been run. The database migrations (`supabase/migrations/0001_init.sql`,
`0002_passes.sql`) have not been applied to a real Supabase project, and the Supabase client in
`Quiblee/Services/` has never talked to one.

## Not verified

- Any SwiftUI screen, animation, haptic, widget or the share extension on a device or simulator.
- Types and names. Every SwiftUI file is syntax-checked only. During the redesign the names and
  argument labels each file calls were checked by reading and searching, not by a compiler.
- **The whole weather design as it appears:** colours, contrast of ink text on the frosted cards
  and of white text on the dark skies, sizes, spacing, and how the skies, clouds and rain move.
- **That the pictures load.** The image names used in code (`QuibCloud`, the `Art...` images, the
  mascot poses) were matched against the asset catalogs by name only.
- **Asset catalogs per target.** By `project.yml`, the share extension compiles all of
  `Quiblee/DesignSystem` (so it has the pictures), and the widget target compiles only
  `Quiblee/DesignSystem/Tokens` (so it has none, and the widgets use no picture). Neither has been
  built.
- How the drifting clouds and falling rain perform, and what they cost in battery.
- The sky map's performance with many reels and steps.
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
3. **Design: the light weather design** (2026-12-27). Skies, frosted white cards, ink text, sun
   yellow as the one accent, light mode only. The owner's rule: illustrations are pictures, never
   made of drawn shapes. The earlier dark design in `preview-app/` is no longer the reference.
4. **Names on screen:** Drizzle for Starter and Downpour for Unlimited. Ids, prices and limits
   unchanged.
5. **Still open: Instagram captions.** Apply for Meta's oEmbed access, or accept that Instagram
   plans lean on the person's own note.
6. **Still open: Terms and Privacy pages.** The app links to `https://quiblee.app/terms` and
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
   `quiblee_unlimited_yearly`. Enter Drizzle and Downpour as their display names, so Apple's
   purchase sheet matches the paywall. Test purchase, restore and expiry with a sandbox account.
5. **Server (for real plans).** Create the Supabase project, apply both migrations, deploy the four
   functions, set the `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets, and add `Quiblee/Resources/Supabase.plist`
   (`supabase/README.md`).
6. **Live privacy and terms pages** at the two links the app opens. Drafts are in `docs/legal/`.
7. **Look at every picture on a device.** The cloud pictures (Quib's poses and `QuibCloud` in
   `Quiblee/DesignSystem/Mascot/Mascot.xcassets`), the illustrations in
   `Quiblee/DesignSystem/Art/Art.xcassets` and the app icon have not been seen in the app. Replace
   any that look soft with a higher-resolution file of the same name.
8. **TestFlight** with a few people before submitting for review.

## Known gaps

- **"Bring them back" for postponed steps is not built.** Today counts steps moved to tomorrow, but
  AppState has no action yet to move them back to today, so the button from the preview is missing.
- Icons are Heroicons (24px solid) only, stored as path data and drawn by `QIcon`. No SF Symbols.
  Illustrations are Fluent Emoji 3D images. Both licence notices are in `docs/THIRD_PARTY.md` and
  on the Acknowledgements screen, and must ship with the app.
- The widgets cannot show the cloud picture, because the picture catalogs are not in the widget
  target (`project.yml`). Adding `Quiblee/DesignSystem/Mascot/Mascot.xcassets` to that target
  would allow it.
- The "looks vibe-coded" ban list in `docs/DESIGN.md` section 7 was written for the earlier dark
  design and has not been redone.
- Some names in the code are left over from earlier designs (for example the card component is
  `QSlab`, the progress screen is `ProgressScreen`, the sky map's files are `MindMap...`, and the
  pass tiers are `starter` and `unlimited`). They work; renaming them is tidying, not a fix.
- Sign in with Apple is not built. Until it is, deleting the app loses the anonymous account and its
  server data.
- Refunds and cancellations are not handled server-side yet (needs App Store Server Notifications).
- No Live Activity. No trial-ending reminder; the paywall does not promise one.
- "Erase everything" in Settings deletes the server account through the `delete-account` function
  and then clears the phone. It has not been run against a real Supabase project.
- No UI tests. Only the shared logic and the server functions have unit tests, so overall test
  coverage is well under 80%.
