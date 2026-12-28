# App Store submission pack

Everything below was prepared without a Mac. Nothing here has been through Xcode, TestFlight or
App Review. Items in square brackets are for you to fill in.

## 1. What is already in the project

| Item | Where | Note |
|---|---|---|
| App icon (1024 px, no transparency) | `Quiblee/Resources/Assets.xcassets/AppIcon.appiconset` | Quib, the cloud, on a blue sky. Check how it looks at small sizes on a device. |
| Launch screen colour | `LaunchBackground` colour in the same catalog, wired in `project.yml` | Plain light blue (#DCE8F7), no logo. |
| Light mode only | `UIUserInterfaceStyle: Light` in `project.yml` | The app has no dark theme. |
| Privacy manifests | `Quiblee/Resources/PrivacyInfo.xcprivacy`, `QuibleeShare/`, `QuibleeWidgets/` | No tracking. Declares UserDefaults (reason CA92.1) and, for the app, user ID, other user content and purchase history, all for app functionality. |
| Export compliance | `ITSAppUsesNonExemptEncryption: false` in `project.yml` | The app only uses HTTPS. |
| Subscription terms on the paywall | `Quiblee/Features/Paywall/` | Price, period, trial and auto-renew text come from StoreKit; Restore, Terms and Privacy links are shown. "Not now" always closes it. |
| Restore purchases and Manage subscription | Settings and paywall | |
| Erase my data | Settings, "Erase everything and start over" | Deletes from the phone and from the server (`delete-account` function). |
| Open-source notices | Settings, Acknowledgements | Heroicons (icons) and Fluent Emoji (illustrations), both MIT. Full text in `docs/THIRD_PARTY.md`. |
| No unused capabilities | `project.yml` | Sign in with Apple was declared but never built, so it is removed. |

## 2. What only you can do, in order

1. **Build it.** On a Mac: `brew install xcodegen`, run `xcodegen` in the project folder, open
   `Quiblee.xcodeproj`, set your team, and build. Fix the type errors the first build shows.
   The app has never been compiled.
2. **Change the identifiers** in `project.yml` if `app.quiblee.ios` and `group.app.quiblee` are not
   yours, and register the App Group for all three targets in the Apple Developer portal. The share
   extension and the widgets read the app's data through it.
3. **Run it on a real iPhone.** Share a reel from Instagram, TikTok and YouTube and check that
   Quiblee appears in the share sheet and receives the link. This has never been tested.
4. **Create the four products** in App Store Connect, all in one subscription group. The prices
   were **approved by the owner on 2026-12-19**; enter them as listed.
   - `quiblee_starter_monthly`: Starter, 10 plans a month, $3.99 a month
   - `quiblee_starter_yearly`: Starter, $29.99 a year
   - `quiblee_unlimited_monthly`: Unlimited, $7.99 a month
   - `quiblee_unlimited_yearly`: Unlimited, $39.99 a year, 7-day free trial as an introductory offer
   The app shows Starter as **Drizzle** and Unlimited as **Downpour**. The ids above do not change.
   Enter Drizzle and Downpour as the products' display names in App Store Connect, so the name on
   Apple's purchase sheet matches the name on the paywall.
   Put Unlimited above Starter in the group's ranking, so a change between them is an upgrade or a
   downgrade. Check the exact ids against `ProductCatalog` in
   `QuibleeCore/Sources/QuibleeCore/ProductCatalog.swift`. Test purchase, restore and expiry with a
   sandbox account.
5. **Backend.** Without `Supabase.plist` the app runs fully on the phone, with template plans. For
   real plans: create the Supabase project, apply `supabase/migrations/0001_init.sql` and
   `0002_passes.sql`, deploy the four functions, set the `ANTHROPIC_API_KEY` and `PLAN_MODEL` secrets, and add
   `Quiblee/Resources/Supabase.plist` (see `supabase/README.md`).
6. **Publish the two web pages** the app links to: `https://quiblee.app/privacy` and
   `https://quiblee.app/terms`. Drafts are in `docs/legal/`. App Review opens these links.
7. **Screenshots.** Take them from the simulator (6.9-inch iPhone is required; 6.5-inch is
   accepted as well). Suggested set: the sky map with a few clouds and their drops, the importance
   quiz, a plan, the step focus timer, Drift, Climate, the widgets.
8. **TestFlight** with a few people from the waitlist before you submit for review.

## 3. Listing text (draft)

- **Name (30 max):** Quiblee: Reels into Plans
- **Subtitle (30 max):** Do the things you save
- **Category:** Productivity. Secondary: Lifestyle.
- **Keywords (100 max):** `saved reels,habit tracker,planner,routine,daily plan,reel,shorts,to do,goals,reminder,self care`
- **Promotional text (170 max):** You save reels you never go back to. Send one to Quiblee, say how much it matters, and get a small plan you can actually do today.
- **Description:**

  You save a reel because you want to do what is in it. Then it sinks into a folder you never open.

  Quiblee gives those saves somewhere to go.

  • Share a reel, TikTok or Short to Quiblee from the share sheet. It becomes a cloud on your sky.
  • Answer six quick questions about how much it matters to you.
  • The cloud rains a small plan: a first step for today, then the next ones, placed in your day.
  • Focus on one step with a timer, make it smaller on a hard day, or move it to tomorrow.
  • The last step becomes a daily habit. See what you actually did this week in Climate.
  • Widgets for the Home Screen and Lock Screen.

  Quiblee never watches or downloads the video. It only keeps the link and what you tell it.

  Free: save as many reels as you like.
  Drizzle: 10 plans a month.
  Downpour: a plan for every reel you save.

  Drizzle and Downpour are auto-renewing subscriptions, billed monthly or yearly. Payment is
  charged to your Apple Account. They renew unless cancelled at least 24 hours before the end of
  the period. Manage or cancel in your App Store account settings.

  Terms: https://quiblee.app/terms
  Privacy: https://quiblee.app/privacy

- **Support URL:** [a page or email address on quiblee.app]
- **Copyright:** [year and your name or company]

Do not use the words Instagram, TikTok or YouTube in the app name, subtitle or screenshots in a way
that suggests a partnership. Naming them in the description as places you can share from is normal.

## 4. App Privacy answers (the "nutrition label")

If you ship **without** the Supabase backend: "Data Not Collected". Everything stays on the phone.
In that case also remove the three collected data types from `Quiblee/Resources/PrivacyInfo.xcprivacy`.

If you ship **with** the backend, declare these, all "linked to the user", none used for tracking,
purpose "App Functionality":

| Data type | What it is |
|---|---|
| Identifiers: User ID | The anonymous account id Supabase creates |
| User Content: Other User Content | Reel links, your notes, quiz answers, plans and check-offs |
| Purchases: Purchase History | Which pass (Starter or Unlimited, shown as Drizzle or Downpour) is active and when it ends |

No name, email, contacts, location, photos, advertising data or analytics are collected.

## 5. Age rating and review notes

- **Age rating:** answer "None" to every content question. The app shows no web content and no
  user-generated content from other people.
- **Notes for the reviewer (paste into App Review Information):**

  Quiblee turns a saved short video link into a small personal plan. No account or sign-in is
  needed. To test: complete the onboarding (about a minute), then paste any Instagram, TikTok or
  YouTube Shorts link in the "Send your first reel" window, or share one to Quiblee from those apps.
  Saving reels is free; each saved reel shows as a cloud. Tapping "Make it rain" under a cloud
  asks for a plan, which needs a Drizzle or Downpour subscription; the paywall that opens can be
  closed with "Not now". The app
  stores only the link and the person's answers; it does not download or display the video. Data
  can be erased in Settings > Erase everything and start over.

## 6. Things App Review commonly rejects, and where this app stands

| Risk | Status |
|---|---|
| Crashes or broken flows | Unknown until it is built and run. This is the real gate. |
| Paywall missing price, period, renewal terms, restore or links | Present in code; verify on screen. |
| Privacy and Terms links that do not open | You must publish the two pages. |
| Declared capability that is not used | Sign in with Apple removed. |
| No way to delete server data | Erase in Settings deletes it. |
| Low-quality or placeholder artwork | The icon and Quib are stored pictures of the cloud; the illustrations are Fluent Emoji 3D images (MIT). None has been seen on a device. |
| Third-party artwork without its licence | Both MIT notices are shown in Settings > Acknowledgements. |
| Minimum functionality | Saving reels and the sky map work without paying; plans, and so steps and habits, need a pass. Worth checking that App Review accepts this. |
