# Quiblee iOS — shared brief (read first)

Every agent on this project reads this file before doing anything. The project manager owns it.

> **Note, 2026-12-27.** The owner replaced the dark design with a light weather design. Where this
> brief describes the look or the home screen, it is out of date: the product paragraph (the home
> screen is now a sky map of clouds and drops), requirement 4 (the aesthetic is now skies, frosted
> white cards, ink text and sun yellow, light mode only) and requirement 7 (illustrations are now
> Fluent Emoji 3D pictures and the app's own cloud pictures, never drawn in code; weather words are
> the app's vocabulary). The passes are shown as Drizzle (Starter) and Downpour (Unlimited); ids,
> prices and limits are unchanged. `docs/DESIGN.md` and `docs/PRODUCT.md` describe the app as it is
> now. The rest of this brief has not been rewritten.

## The product in one paragraph
Quiblee turns saved short videos into real life. A person shares a Reel, TikTok or Short to the app.
The app asks a short quiz about how much that reel matters to their actual life. From the answers
it writes a small plan that is placed into their day, and the last step becomes a tracked habit.
Saving reels is free; a plan needs a pass (Starter, 10 plans a month, or Unlimited). The home
screen is a mind map: "Reels you send" on the left, each reel a node, each plan's steps a chain of
nodes to its right. Life areas are called "areas". A saved reel without a plan is "waiting" and
shows as locked.

## Founder's requirements (binding)
1. Native iOS, Swift / SwiftUI. iOS 17.0 minimum. No third-party Swift dependencies.
2. **Design is the most important part.** The single job of every agent is to remove staticness:
   nothing on screen should feel like a dead, flat list. Interactive, physical, responsive.
3. Lots of purposeful motion ("add 300 animations to the normal onboarding and app when
   necessary"). Every animation is triggered by something (an entrance, a tap, a state change);
   the only endless loops are the few the preview has. Respect Reduce Motion.
4. Aesthetic (approved): **black, white and gray gradients, plus one gray-blue.** The gray-blue
   gradient is for main buttons and selected choices; a white-to-gray gradient (`QGradient.bright`)
   is for progress, done states and the one offer button. There is no orange anywhere. Cards are
   rounded gradient cards with a soft shadow. Tokens are in `Quiblee/DesignSystem/Tokens/QColor.swift` (`QColor`, `QGradient`). The
   reference for the look is the web preview in `preview-app/`.
5. **No lines.** No hairline dividers, no 1px borders, no outlined cards, no stroked icons as
   decoration. Separate things with tone, spacing and soft shadow instead.
6. Must NOT look "vibe coded" / AI-generated. Research the common tells and do the opposite.
7. Imagery: **no hand-drawn illustration and no nature imagery or words.** The only pictures are
   the mascot, plain gray reel tiles (`QReelTile`) and Heroicons. The mascot, Quib, is the founder's
   real artwork, drawn as whole-image poses (no moving limbs). He appears in onboarding, in the
   pop-ups (first reel, paywall, plan ready, step done) and in the "writing your plan" moment,
   always on top of everything. He is never on the map, Today, the plan screen, Progress or
   Settings.
8. Onboarding: 15 screens that qualify the person (four questions), with no skip and no paywall
   inside it. The paywall appears only when a person asks for a plan on their own reel. The
   "Send your first reel" pop-up after onboarding cannot be dismissed until a reel exists.
9. Reel ingestion must work reliably through the iOS share sheet, because the app cannot watch
   the video itself.
10. Haptic feedback and Home/Lock Screen widgets: plan them and wire the foundations.
11. Backend: Supabase only (Postgres + Auth + Edge Functions). No other backend service.
12. Explanations for the founder are written in plain, basic logic — in docs, never in the app UI.

## Quiblee brand, as the app uses it
- Background: a near-black gradient, lighter at the top (#1E2025 to #0B0C0F).
- Cards: a dark gray gradient (#31343B to #202227) on a soft shadow.
- Text: off-white headlines (#F5F5F3), gray secondary (#A6A9B0), darker gray for small labels.
- Gray-blue (#B3C4DB to #7C93B4 to #5E779B): main buttons and selected choices, with dark text.
- Bright (#FFFFFF to #D9DBDF to #A6A9B0): progress, done states and the one offer button, with dark text.
- Mascot: Quib, a glossy blue character with big eyes. He is the only saturated colour on screen.
  Friendly, companion energy. Details in `docs/DESIGN.md` section 4.
- Type: large, tight, bold system sans. Calm.
- Shapes: fully rounded pills for actions, big soft-radius cards, generous spacing.
- Mood: calm, premium, dark, playful but grown-up.

## Hard constraints of this workspace
- Linux container. No Xcode. SwiftUI cannot be compiled here, so the app has never been built or
  run (see `docs/STATUS.md`). Write conservative, well-known iOS 17 APIs only; never invent an API.
  If unsure an API exists, use a simpler one you are sure of.
- Network is a restricted allowlist. Many sites are blocked by the proxy. Do not hunt around a
  block and never fabricate a source, a figure or a URL. Say what you could not reach.
- Project root: /home/user/quiblee-ios. Stay inside the directories you are assigned.
- A pre-tool hook ("Fact-Forcing Gate") may block your first shell command or a new file until
  you state a few facts in plain text (the request in one sentence, what the command or file is
  for, that it duplicates nothing, where it is referenced). State them briefly and retry.
- No emoji in app UI. No placeholder lorem text. No TODO-stub screens.
- Do not spawn further agents. Your final message is your deliverable: say what you built,
  what you verified, and what is unverified.
