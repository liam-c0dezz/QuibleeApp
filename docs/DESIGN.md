# Quiblee — DESIGN.md

Owner: Design Director. Read BRIEF.md first. This file describes the design as the code in
`Quiblee/DesignSystem/` has it. The approved visual reference is the web preview in `preview-app/`.
The app itself has never been built or run (see STATUS.md), so everything here describes what the
code says, not what has been seen on a phone.

---

## 1. Thesis (five sentences)

1. The app is **black, white and gray**, painted as soft gradients, so the screen is calm and the
   content is what you look at.
2. There is exactly **one colour**: a **gray-blue** gradient that means "press this" or "you picked
   this". "Progress", "done" and "the offer" use a **bright white-to-gray** gradient. There is no
   orange anywhere.
3. **Quib, the mascot, is the personality of the guided moments.** He leads onboarding, appears in
   the pop-ups (first reel, paywall, plan ready, step done) and in the "writing your plan" moment,
   and is the only saturated thing on screen when he is there. The everyday screens (the map, Today,
   a plan, Progress, Settings) have no mascot, so they stay quiet.
4. There is **no illustration**: the only pictures are Quib, plain gray reel tiles and one set of
   solid icons.
5. There are **no lines anywhere**: things are separated by tone, spacing and a soft shadow, and
   kept alive by motion.

---

## 2. Tokens

### 2.1 Colour (`QColor`, hex)

Flat colours are for text, icons and small marks. Surfaces use the gradients in §2.2.

| Token | Hex | Role |
|---|---|---|
| `ground` | #17181C | Flat stand-in for the background where a gradient cannot be used |
| `groundDeep` | #0B0C0F | Wells, sunken areas, the tile of a waiting reel |
| `slab` | #202227 | Dark card tone |
| `slabRaised` | #31343B | Lighter card tone: empty progress tracks, check circles |
| `white` | #F5F5F3 | Off-white marks |
| `ink` | #0B0D11 | Text on gray-blue, bright and white surfaces |
| `mist` | #8A8E97 | Mid gray |
| `textPrimary` | #F5F5F3 | Headlines and body |
| `textSecondary` | #A6A9B0 | Secondary copy |
| `textMuted` | #6F727A | Small labels, disabled. Never for body copy |
| `blue` / `blueLight` / `blueDeep` | #7C93B4 / #B3C4DB / #5E779B | The gray-blue, as flat tints (links, small counts, the slider) |
| `bright` / `brightLight` / `brightDeep` | #F5F5F3 / #FFFFFF / #A6A9B0 | The bright accent, as flat tints (the importance number, done counts) |

Area tints (`QColor.area(i)`), in the fixed order Body, Mind, Craft, Home, People, Play:

| i | Area | Hex |
|---|---|---|
| 0 | Body | #B3C4DB |
| 1 | Mind | #9FB1CB |
| 2 | Craft | #C9CCD2 |
| 3 | Home | #8A8E97 |
| 4 | People | #7C93B4 |
| 5 | Play | #A6A9B0 |

They are steps of gray and gray-blue on purpose: areas differ by **name first** and tint second, so
no area gets a colour of its own. Indices wrap modulo 6 (negative indices are made positive). Text
on an area tint is `ink`.

### 2.2 Gradients (`QGradient`)

Every filled surface uses one of these.

| Token | Colours | Direction | Use |
|---|---|---|---|
| `ground` | #1E2025 → #0B0C0F | top to bottom | The screen background (`QGround`), lighter at the top |
| `card` | #31343B → #202227 | top-leading to bottom-trailing | Cards, rows, the speech bubble, gray buttons |
| `blue` | #B3C4DB → #7C93B4 → #5E779B | top-leading to bottom-trailing | Main buttons and selected choices. `ink` text |
| `bright` | #FFFFFF → #D9DBDF → #A6A9B0 | top-leading to bottom-trailing | Progress, done states and the one offer button. `ink` text |
| `white` | #FFFFFF → #D9DBDF | top-leading to bottom-trailing | Light surfaces, such as the selected plan on the paywall. `ink` text |
| `tile(n)` | four gray pairs, picked by `n` | top-leading to bottom-trailing | Reel tiles, so neighbouring tiles differ |

Rules:
- **Gray-blue means action or selection.** The main button on a screen, a picked chip, a picked
  answer. One main button per screen.
- **Bright means progress, done or the offer.** Today's bar, the importance number, a checked step,
  the "writing your plan" bar, the week bars in Progress, "Unlock the plan", and the single purchase
  button on the paywall. It is never used for an ordinary button.
- Everything else is gray. No third colour is added for areas, warnings or decoration.
- No gradient text, no glow, no glass.

### 2.3 Type (`QType`, system fonts only)

| Token | Design | Base size (text style) / weight | Tracking | Use |
|---|---|---|---|---|
| `display` | .default | 48 fixed / .heavy | -1.6 | The name on the launch screen, the nudge time, the Today title |
| `title` | .default | 28 (.title) / .bold | -0.8 | Screen titles |
| `headline` | .default | 20 (.title3) / .semibold | -0.3 | Row titles, buttons |
| `body` | .default | 16 (.callout) / .regular | -0.1 | Copy, line spacing +3 |
| `bodyStrong` | .default | 16 (.callout) / .semibold | -0.1 | Step titles, chips, Quib's speech bubble |
| `caption` | .default | 13 (.footnote) / .medium | 0 | Supporting lines |
| `label` | .monospaced | 11 (.caption2) / .semibold | +1.4, uppercased | Small structural labels ("NEXT UP", "MY REELS", "2/5 TODAY") |
| `mono` | .monospaced | 15 (.subheadline) / .medium | 0 | Numbers, times, counts |
| `numeral` | .monospaced | 64 fixed / .black | -2 | The importance number and the saved-reels count |

`QType` also defines `monument` (88 fixed, black), `serifDisplay`, `serifItalic` and `mascotVoice`
(rounded). No screen uses them at the moment.

All text-style based tokens scale with Dynamic Type; the fixed-size tokens get
`.minimumScaleFactor(0.5)` and `display` a 3-line limit through `qText(_:)`. `qText` reads
`qSurfaceIsLight` from the environment (set by light cards) and defaults to ink there.

Sentence case headlines. No Title Case. Uppercase only in `label`.

### 2.4 Spacing — `QSpace` (pt)

`xxs 2 · xs 4 · s 8 · m 14 · l 22 · xl 34 · xxl 52 · xxxl 84`. Steps increase about 1.55x, so adjacent
values always look different. Screen side margin is `l` (22). Padding inside a card is even: 18 on
every side (`QSpace.plinth`), or 14 for small cards and chips (`plinthCompact`). Cards in a stack
are `m` apart.

### 2.5 Shape — `QRadius`

| Token | Value | Use |
|---|---|---|
| `slab` | 20 | Cards |
| `card` | 22 | Sheets |
| `pill` | 999 | Buttons, chips, toggles, sliders, progress bars |

Rows inside a screen (a step, a reel, a choice) use an 18pt radius, and reel tiles 12 to 16.
The speech bubble has 20pt corners with one 6pt corner on the side Quib stands, which is its tail.
All corners are continuous (squircle) corners.

### 2.6 Elevation without borders

A card is a gradient surface on one soft shadow (black at 35%, 14pt blur, 8pt down). That is the
only elevation. A card at rest does not move; pressed it sinks 2pt, lifted it rises 4pt (`QOffset`).
Selection is a change of surface, not an outline: a picked choice takes the gray-blue gradient, a
done step the bright one, the picked paywall plan the white one.

---

## 3. The no-lines rule in SwiftUI terms

| Banned | What is used instead |
|---|---|
| `Divider()` | A `QSpace` gap between cards |
| `.border(...)` | Tone contrast between the card gradient and the ground |
| `.stroke` / `.strokeBorder` as decoration | A filled shape |
| `.overlay(RoundedRectangle().stroke(...))` | The card's soft shadow |
| Outlined SF Symbols as decoration | A solid `QIcon` (Heroicons solid), or no icon |
| List separators / `insetGrouped` default lists | A `LazyVStack` of cards |
| `TextField` with `.roundedBorder` | Text on a dark well |
| Progress ring stroke | `QProgressBar`, a filled capsule |
| Focus rings / outline selection | A change of gradient |
| Underlined links | Weight change and the gray-blue tint |

The code has no `Divider`, `.border`, `.strokeBorder` or material backgrounds in any screen.

---

## 4. Quib, the mascot, and the other pictures

### 4.1 Quib

Quib is the blue Quiblee character. He is **the founder's real artwork**, not a drawing made for the
app. The current images were cut from a screenshot, so they are **low resolution** and should be
replaced with the original high-resolution file (STATUS.md).

**How he is built** (`Quiblee/DesignSystem/Mascot/`):
- **Whole-image poses.** Each pose is one complete picture in `Mascot.xcassets`: QuibProud,
  QuibShy, QuibWave, QuibCheer, QuibThink and QuibPoint. There are no separate arms or feet and no
  repeating arm motion (the owner asked to stop "the thing where the left arm flows right and back").
- **Eight pose names** (`QMascotPose`) map to the six pictures: `idle` and `proud` share the proud
  picture, `sleepy` and `shy` share the shy one; `wave`, `cheer`, `think` and `point` have their own.
  A pose change cross-fades with a small squash.
- `QMascotFacing` mirrors him to face the leading or trailing side.
- `size` is his width in points; the artwork is square.

**Moves** (`QMascotMove`), each played once on a trigger (an entrance, a tap, a reaction), never on a
loop: `zoom`, `drop`, `spin`, `peekLeading`, `peekTrailing`, `near`, `flip`, `tiny`, `loop`, `hop`,
`look`, `puff`, `squash`, `nod`, `leanLeading`, `leanTrailing`, `celebrate`, `settle`. He does not
play random antics by himself (`QMascotMove.antics` is empty). The one ambient motion is a gentle
float, as in the preview.

**Always on top.** The owner's rule: "Make sure quib is never behind an element." `QMascot` carries
`.zIndex(QMascotLayer.top)`; containers use `.qMascotOnTop()`; over a whole screen or card he goes in
`.qMascotOverlay(...)`; inside a sheet he lives in the sheet's own content, because a sheet is a
separate layer above the screen.

**How he talks.** `QMascotTalk` is Quib plus a speech bubble (`QSpeechBubble`), with Quib on the
leading side, the trailing side or on top. The words come in one by one, are always short, first
person and plain ("Hi there! I am Quib!").

**Where he is:**
- **Onboarding:** on every screen, flying from his spot on one screen to his spot on the next, with
  an entrance move per screen.
- **Pop-ups:** "Send your first reel" (pointing, drops in), the paywall (proud), plan ready
  (cheering), step done (proud, or cheering when the plan is finished).
- **"Writing your plan":** thinking, 150 points, above everything.
- **Nowhere else.** Not on the map, Today, the plan screen, Progress, Settings or the quiz ("make
  sure he's not findable on the dashboard").

**Accessibility:** VoiceOver reads him as "Quib" with his pose ("waving"). With Reduce Motion on he
holds still in his pose and plays no moves.

### 4.2 Reel tiles

A saved reel is shown as `QReelTile`: a plain gray gradient tile with a solid play mark. Quiblee
never shows the video or its thumbnail. Tiles take one of four gray gradients by position, so
neighbours differ. A reel without a plan has a locked node after it on the map.

### 4.3 Icons

One library: **Heroicons, 24px solid** (MIT; notice in `docs/THIRD_PARTY.md`). The outlines are
stored as path data in `QIconPaths.swift` and drawn by `QIconView`, which takes its colour from
`foregroundStyle` and grows with the person's text size. There are 23 icons: arrows and chevrons,
check, check-circle, close, plus, minus, bell, lock, play, share (paper plane and
arrow-up-on-square), settings sliders and a few more. No SF Symbols, no emoji, no second icon set.

### 4.4 What there is not

No illustration, no photographs, no generated or decorative backgrounds, no textures, and no nature
imagery or words. If a screen feels empty, the answer is one plain line of text, not a picture.

---

## 5. Motion language

### 5.1 Tokens (`QMotion`)

| Token | Definition | Use |
|---|---|---|
| `snap` | spring(response 0.22, damping 0.9) | Press response, toggles, selection |
| `spring` | spring(0.38, 0.78) | Default UI motion |
| `bouncy` | spring(0.45, 0.58) | Quib's bubble, chips landing, celebration |
| `heavy` | spring(0.6, 0.7) | Cards and screen changes |
| `drift` | easeInOut 2.6s | Ambient loops, always repeat-autoreverse |
| `settle` | spring(0.7, 0.86) | Things coming to rest |
| `reveal` | timingCurve(0.7, 0, 0.2, 1) 0.65s | Wipes and reveals |
| `monument` | spring(0.9, 0.72) | Full-screen changes, such as quiz to "writing your plan" |
| `stagger(i, base 0.045)` | `spring` delayed by i * base | Lists of entering items (i capped at 8) |

### 5.2 Choreography rules

1. **Mass decides speed.** Small things snap, cards are heavier, full-screen changes are slowest.
2. **Cause before effect.** A press dips first, the consequence follows.
3. **One protagonist per beat.** Usually that is Quib; the rest of the screen holds while he moves.
4. **Stagger caps at 8 items** (about 360ms). Anything beyond appears with the 8th.
5. **Routine actions are quick.** Bigger motion is kept for rarer moments: a new plan, a whole day
   done, arriving on a screen.
6. **Quib is the ambient loop.** Nothing else on a screen moves by itself all the time.
7. **Interruptible.** Everything is a spring or state-driven; nothing blocks input.
8. **Haptic lands on the contact frame**, not at the start of the motion.

### 5.3 Where the motion is

Every animation has a cause: a screen arriving, a tap, or a change of state. The only endless loops
are the ones the preview has: Quib's float, the shine on a main button, the halo behind the first-reel
pop-up, the flowing dashes on finished wires, and the pulse on a locked node.

| Place | What moves |
|---|---|
| Any screen arriving | Items rise in one after another (`qAppear`, staggered) |
| Any button | Dips when pressed (`QPressableStyle`, `QPillButton`); the main onboarding and pop-up buttons carry a shine |
| Onboarding | The progress bar fills between screens; screens slide forward or back; answers slide in staggered and pop when picked; speech bubbles fill word by word; numbers count up; Quib flies between spots |
| Map (home) | A new reel node lands (drops, overshoots, settles); wires draw in; finished wires carry flowing dashes; a locked node pulses; a checked node pops |
| First-reel pop-up | Rises with an overshoot over a halo; Quib drops in; the platform chips light in turn |
| Quiz | The progress bar fills from question to question; pages slide forward or back; answers slide in one after another (0.22 s, then every 0.06 s) and pop when picked; the importance number counts to its new value; the plan size slides in |
| Writing your plan | Quib loops in, thinking; three lines tick in 0.55 s apart; the bar fills over 1.9 s |
| Plan screen | Step cards rise in; a done card turns bright and its check draws in; the status line slides when it changes; "Unlock the plan" pops in |
| Step focus | The timer beats while it runs; the timer bar fills; panes slide between focus, done and ready |
| Step done | Progress pips fill one after another |
| Today | The count rolls; the bar fills; a check draws in with a small pop; the count jellies when the day is finished |
| Progress | The streak and the three stats count up from zero; the percent bars fill; the week bars rise from the bottom one after another |
| Toast | Drops in from the top and goes away by itself |

### 5.4 Motion primitives

In `QMotionModifiers.swift`, `QMotionLoops.swift` and `QMotionReactions.swift`.

Used by screens today: `qAppear`, `qPressable` (and `QPressableStyle`), `qSquash`, `qPopIn`,
`qSlideSwap`, `qShake`, `qCountUp`, `qJelly`, `qWobble`, `qStampIn`, `qRiseFromGround`, `qPulse`,
`qBlurIn`, `qSway`, `qSlabDrop`, `qBreathe`, plus `qMascotMove` for Quib's moves.

Also available, not used by a screen at the moment: `qFloat`, `qHeartbeat`, `qDriftAcross`,
`qOrbit`, `qSpin`,
`qReveal`, `qFlip` and `QFlipCard`, `qTilt`, `qMagnetic`, `qRubberBand`,
`qParallax`, `qSkewIn`, `QTypewriter`.

### 5.5 Reduce Motion

When `accessibilityReduceMotion` is on: every token becomes a short `easeInOut(0.2)` cross-fade
(`QMotion.reduced`); ambient loops hold a still frame; Quib stands still in his pose, plays no
moves and does not fly between screens; counting numbers show their value at once; the "writing
your plan" bar and lines appear at once.
Nothing that carries meaning is removed, only travel and loops.

### 5.6 Components (`Quiblee/DesignSystem/Components/`)

| Component | What it is |
|---|---|
| `QPillButton` | The button. Four styles: `primary` (gray-blue), `accent` (bright, the offer and "Unlock the plan" only), `secondary` (gray card), `quiet` (plain text). Dips when pressed |
| `QSlab` / `qSlabBackground` | The card: a gradient surface on a soft shadow, even padding |
| `QProgressBar` | A filled capsule; bright for progress, gray-blue in the quiz |
| `QNumberTicker` | A number that rolls digit by digit |
| `QSlider` | A chunky slider with stops; each stop ticks |
| `QToggle` | A pill track with a round white knob |
| `QChip`, `QSegmented` | A selectable pill and a segmented control (selected is gray-blue or light) |
| `QToast` | A card that drops in from the top |
| `QBottomSheet` | A card rising from the bottom over a dimmed ground |
| `QMascot`, `QMascotTalk`, `QSpeechBubble` | Quib and his bubble (§4.1) |
| `QMascotLayer`, `qMascotOnTop`, `qMascotOverlay` | Keep Quib above everything (§4.1) |
| `QReelTile`, `QGround` | The gray reel tile and the screen background |

Feature-level pieces worth knowing: `CountingNumber` and `CountUpNumber` (Progress folder) count
through every number on the way to a new value; the quiz and Progress use them.

---

## 6. Haptics (`QHaptics`)

The full vocabulary, the feel of each case and the rules are in `docs/HAPTICS.md`. In short, each
feel has one meaning:

| Moment | Case | Used when |
|---|---|---|
| Navigation | `.navigate` | Moving to another screen, opening or closing a sheet |
| Choosing | `.select` | Picking an answer in onboarding or the quiz, a toggle, a picker |
| Reel lands | `.reelLanded` | A saved reel appears on the map |
| Plan ready | `.planReady` | A plan has been written |
| Step done | `.stepDone` | A step is checked off |
| Celebration | `.celebrate` | The last step of a whole plan, or of the whole day, is checked (instead of step done) |
| Refused | `.warning` | A link that is not a reel; asking for a plan without a pass |
| Timer minute | `.timerMinute` | Each full minute of the focus timer |
| Node picked up / dropped | `.nodePickUp` / `.nodeDrop` | Dragging a node on the map |

One haptic per action; never one for something the person did not do (the timer tick is the gentle
exception); small ticks are limited to one every 80 ms; Settings can turn them all off.

---

## 7. Anti vibe-coded list (tell → what Quiblee does)

The founder asked for 150. Sources reachable here support **107 distinct tells** (after merging
near-duplicates); **23 more** are my own judgement (#78 and #109–130), labelled **[J]**. Total **130**.
I did not pad to 150. Source keys are in §8.

The approved design uses three things that appear on these lists: gradient surfaces, soft shadows and
a dark theme. They are deliberate, and each is used in a narrow way that the item explains. Those
items are marked **(deliberate)**.

### Colour and surface
1. Purple/indigo-to-blue gradient (Tailwind indigo-500 default) [S2,S9,S11,S4] → **(deliberate)** Gradients are used, but they are gray. The only coloured one is a muted gray-blue, with a fixed meaning. No purple, no indigo.
2. Default gradient page backgrounds [S1] → **(deliberate)** The background is one near-black gradient, lighter at the top, with no hue.
3. Gradients all running the same direction [S1] → **(deliberate)** Surfaces share one direction on purpose, so they read as one light. The background runs top to bottom.
4. Gradient / rainbow text [S1,S3,S12] → Text is always one solid colour.
5. Neon glow text [S1,S3] → No glows on type; emphasis by weight and size.
6. Glow on everything, outer-glow shadows [S1,S3] → No glows. One soft black shadow under cards, nothing coloured.
7. Glow rings under floating elements [S1] → None.
8. "Aurora" glow blobs behind dark heroes [S4] → Nothing sits behind content except the plain background.
9. Glassmorphism / frosted cards everywhere [S1,S4,S12] → No `.material` anywhere; cards are opaque.
10. Heavy soft drop shadows on flat cards [S1] → **(deliberate)** Cards do have a soft shadow. It is one fixed value, used only under cards and the speech bubble.
11. Untinted generic shadows [S3] → **(deliberate)** The shadow is plain black at 35%; on a near-black ground it reads as depth, not as a gray smear.
12. Pure black #000 [S3] → The darkest surface is #0B0C0F.
13. Oversaturated accents [S3] → The gray-blue is muted. The bright white-to-gray accent is kept for progress, done and the offer.
14. Several competing neon colours at full saturation [S4] → Two colours in the whole app.
15. Bright accent on light background with low contrast [S1] → Gray-blue, bright and white surfaces carry ink text only.
16. Dark mode by default with no reason [S5] → Dark is the brand's own choice and lets Quib be the brightest thing on screen.
17. Cream page + serif + terracotta "AI default look" [S10,S13] → No cream, no serif in use, no terracotta.
18. Token role drift (CTA colour used as background) [S5] → Gray-blue only fills actions and selections; bright only progress, done and the offer.
19. Animated rainbow borders [S1] → No borders at all.
20. Abstract blob backgrounds [S5] → None.
21. CSS-only fake depth / faked graphics [S1,S5] → No fake graphics; the only pictures are Quib, gray tiles and icons.
22. Status dots on everything [S4] → State is shown in words ("2/5 steps", "Plan locked") and by surface.
23. Identical border radius on everything [S1] → Roles: 20–22 for cards and sheets, 18 for rows, full pill for anything you press.
24. Gradients/blobs/illustration packs as stand-ins for identity [S14] → Identity is one owned character, Quib.

### Typography
25. Inter as default display font [S1,S9,S3,S8] → SF Pro at heavy weights with tight tracking.
26. Overused default fonts generally [S8] → We use system fonts, so distinction comes from setting: weight contrast, tracking, scale, and a mono label style.
27. Stock size ladder 12/14/16/18/24/30/36/48/60/72 [S15] → 11/13/15/16/20/28/48/64.
28. Bold serif everywhere [S1] → No serif on any screen.
29. Serif headings on software UI [S3] → None.
30. Title Case for everything [S1] → Sentence case.
31. All-caps body text [S1] → Caps only on 11pt mono labels.
32. All caps without tracking [S5] → Caps always +1.4 tracking.
33. Loose letter-spacing on body [S1] → Body tracking -0.1.
34. Centre alignment for everything [S1,S5] → Leading-aligned. Centred things are few and chosen: the launch screen, Quib in the pop-ups, the "writing your plan" moment.
35. Uniform font weights [S1] → Weight jumps of at least two steps between levels.
36. 6-line wraps on display text [S1] → Display max 3 lines; rewrite copy rather than wrap.
37. Display type under 24pt [S1] → Display is 48; titles 28.
38. Headlines that read like AI prompts [S1] → Headlines are plain statements from the person's side ("Saved it. Never did it?").
39. Oversized generic H1 [S3] → Big type is kept for one thing per screen: the name, a count or a time.
40. One word swapped into italic/colour for "taste" [S5] → No italic. A two-line title may put its second line in gray-blue, nothing else.
41. Variable fonts at decorative settings [S1] → Standard system weights only.
42. Slab serif as a "tech" signal [S1] → No slab serifs.

### Layout
43. Three equal cards in a row [S1,S9,S3] → Cards stack in one column; the one grid is the six area choices.
44. Centred hero with everything stacked [S1] → No screen is built this way. The home screen is a map of the person's own reels and steps.
45. Text left, image right hero [S5] → No hero images.
46. Full-height fixed containers (`h-screen`) [S1,S3] → Respect safe area and Dynamic Type; onboarding content scrolls so large text never clips.
47. Decorative full-bleed images that carry no information [S1] → No images.
48. Default 12-column grid [S1] → 22pt margin, full-width cards.
49. Symmetric padding everywhere [S1] → Padding inside cards is even on purpose; hierarchy comes from size, weight and gradient instead.
50. Equal-height cards with no shape variation [S1] → Cards size to their content.
51. Identical cards in a big grid [S1,S12] → No big grids.
52. Floating element "library" with awkward gaps [S1,S3] → Every element sits in the one column or on a card.
53. Hero CTA pair with identical weight [S1] → One gray-blue button; the other action is quiet text.
54. Sections separated by identical horizontal lines [S1] → Spacing only.
55. Cards wrapping everything [S5,S1] → Titles, Quib and buttons sit on the ground; only steps, reels and choices are cards.
56. Cards nested in cards [S8] → One containment layer.
57. Thick coloured stripe on one side of a card [S8,S5] → None. An area is named in the card's small line ("Body · 7:15 · 10m").
58. Bento grid as the default layout [S12] → No bento.
59. Mesh-gradient hero [S12] → None.
60. Eyebrow labels over every section [S12] → Small labels only where they name something ("Saved versus done", "Last 7 days").
61. Floating badges/stamps on hero text, pill tags under the hero [S16] → None.
62. Dead blank cells in grids [S16] → Empty states are Quib saying what to do next.
63. Averaging references into a safe middle [S5] → One direction: gray, two colours, one character.
64. A hero that could belong to any product [S9] → Every screen has Quib and talks about reels.

### Content
65. John/Jane Doe names [S1,S3] → No fake people in the UI.
66. Lorem ipsum [S1] → Real copy from day one (BRIEF forbids lorem).
67. Generic placeholder / Unsplash imagery [S1,S3] → No imagery; reels are plain gray tiles.
68. Round, too-perfect numbers (99.99%, 10x) [S1,S3] → Real counts from the person's data. The one example number (247 saved reels, in onboarding) is odd on purpose.
69. Fake brand names (Acme, Nexus) [S1,S3] → None.
70. Filler verbs ("elevate", "seamless", "unleash") [S1,S3] → Plain verbs: save, plan, do, keep.
71. Generic mission statements [S1] → Concrete statements about the person's reels.
72. Centred slogans with no context [S1] → Every line refers to something on screen.
73. Stock testimonial language [S1] → No testimonials.
74. Numbered lists with no order meaning [S1] → Numbers only for real sequence (the three share steps, plan steps).
75. Throat-clearing intros ("welcome to...") [S1] → The second screen starts with the person's problem.
76. Emoji as decoration or icons [S1,S5,S3,S4] → No emoji anywhere (BRIEF); solid Heroicons through `QIcon`.
77. Default initials / egg avatars [S1,S3] → No avatars. The person is a name Quib uses.
78. "AI-powered" / "smart" label copy [J] → Never name the technology; say what it does.

### Interaction and motion
79. Missing loading/empty/error states [S1,S3] → Each screen has them, voiced by Quib ("That did not save. Tap to try once more.").
80. Decorative motion with no cause [S1] → Motion answers "what changed?". The one exception is Quib, who is a character and idles like one.
81. Animating width/height [S1,S3] → Animate scale, offset and opacity. The progress fill travels by offset inside a clipped capsule.
82. Hover-only interactions [S1] → No hidden long-press actions.
83. Fade-up on every element on scroll [S1] → `qAppear` only on first arrival, max 8 items; scrolling content does not re-animate.
84. Long animations on routine actions [S1] → Routine actions are quick springs.
85. Linear easing [S1,S3] → Springs everywhere.
86. Parallax on every section [S1] → No parallax.
87. Continuously animating elements [S1] → One: Quib. He stops under Reduce Motion.
88. Auto-playing video with sound [S1] → No video at all; reels open in their source app.
89. No skeleton states [S1] → Waiting is short and said in words ("Asking the App Store for prices", "writing your plan").
90. Floating action buttons that block content [S1] → The main button is at the bottom of the layout, not floating over content.
91. Static success-only UI [S3] → Same as 79.
92. Default circular spinners [S1,S3] → Quib thinking, with a bar that fills.

### Components
93. Grain/noise filters animating on scrolling containers [S3] → No grain or noise.
94. Mixed icon styles [S1] → One style: Heroicons 24px solid through `QIcon`. No SF Symbols and no hand-drawn glyphs.
95. Filled illustrations next to line icons [S1] → No illustrations and no line icons.
96. Inconsistent button styles [S1] → One button, `QPillButton`, in four fixed styles.
97. Inconsistent input styles [S1] → Text fields are text on a dark well, everywhere.
98. Decorative dividers between elements [S1] → Banned (§3).
99. Stock chart components [S1] → No charts. Progress is a bar and a count; habits are a calendar of squares.
100. Generic notification toasts [S1] → `QToast` is a card that drops in from the top.
101. Default modal styling [S1] → Sheets use the app's own background and corner radius.
102. Unmodified component-library defaults (shadcn) [S3,S2,S11] → iOS equivalent: no stock `List(.insetGrouped)`, stock `Toggle`, stock segmented `Picker`.
103. Uniform outline icon set [S11] → Solid icons only; none used as decoration.
104. Web-style icons and navigation in a "native" app [S17] → Native mechanics kept: sheets, Dynamic Type, VoiceOver labels, 44pt targets.
105. Generic 3D illustrations [S5] → One character, the founder's own, always in a posture and saying something.
106. Generic hero + three features + gradient CTA "shared vocabulary" [S4,S9] → Onboarding is the product in miniature: a reel, a quiz, a plan, a checked step.
107. Same look as every tool's defaults (Tailwind spacing, shadcn, Inter) [S11] → Every default in our stack is replaced by a token in this file.
108. Interfaces that converge on the median of the training data [S6] → The home screen is a mind map of the person's own reels and steps, which no template would produce.

### Native iOS, my own judgement [J]
109. [J] `TabView(.page)` onboarding with dots, icon, title, subtitle → Story screens with Quib flying between them, progress as a filled bar.
110. [J] System blue tint left as accent → Gray-blue and bright tokens set explicitly.
111. [J] `.borderedProminent` default buttons → `QPillButton`.
112. [J] Rows with a tinted rounded-square icon tile at leading edge → Reel rows lead with a gray reel tile, step rows with a check circle. The toast is the one place with a small icon tile.
113. [J] Every screen = ScrollView > VStack of 16pt cards → The home screen has no list at all. Lists exist only where there is a list (today's steps, a plan's steps).
114. [J] Progress ring with a percentage in the middle → Filled bars and "done/planned" counts. (The Lock Screen circular widget uses the system gauge, as that family expects.)
115. [J] Confetti on every success → No confetti. A haptic, a short pop, and Quib cheering in the pop-ups.
116. [J] Flame icon for streaks → No streak badge. A habit shows "n days in a row" and a calendar.
117. [J] `.easeInOut(0.3)` / `.default` on everything → Named tokens by mass.
118. [J] Haptic on every tap uniformly → Haptics map (§6), throttled.
119. [J] Large-title nav bar reading "Home" → No navigation bars. The home screen has no title.
120. [J] SF Symbol `sparkles` for anything AI → No AI iconography.
121. [J] Paywall with three stacked plan cards, "most popular" pill, green check list → Two pass cards, one bright button, a visible "Not now".
122. [J] Gradient ring around avatars (stories) → No avatars.
123. [J] 1pt `.stroke(.white.opacity(0.1))` on every card → Banned (§3).
124. [J] `ContentUnavailableView` defaults for empty states → One plain line and the next action (Quib only where he appears at all).
125. [J] `.ultraThinMaterial` headers → No materials.
126. [J] Swift Charts with default gridlines/axis → No charts.
127. [J] Default green `Toggle` → `QToggle`.
128. [J] Gray `redacted(.placeholder)` skeletons → None; see 89.
129. [J] Settings as a grouped form with chevrons → Evenly spaced cards with direct controls, and Quib at the top.
130. [J] Splash screen that is just the logo centred → The launch screen is Quib arriving, and the whole screen is the start button.

---

## 8. Sources

Access key: **full** = page fetched and read; **snippet** = only search-result excerpts seen.
WebFetch could reach GitHub (raw wiki/raw files) but most other hosts failed DNS in this sandbox.

| Key | Title | URL | Access |
|---|---|---|---|
| S1 | Anti AI slop ban list (Laith0003/ux-skill wiki) | https://github.com/Laith0003/ux-skill/wiki/Anti-AI-slop-ban-list | full (72 items) |
| S2 | Why every AI-built website looks the same: blame Tailwind's indigo-500 | https://dev.to/alanwest/why-every-ai-built-website-looks-the-same-blame-tailwinds-indigo-500-3h2p | snippet (fetch blocked) |
| S3 | taste-skill SKILL.md (bnd-1) | https://raw.githubusercontent.com/bnd-1/taste-skill/main/SKILL.md | full |
| S4 | 7 Signs a UI Has Been Vibe Coded — Fountain Institute | https://www.thefountaininstitute.com/blog/signs-vibe-coded-ui | snippet (fetch blocked) |
| S5 | anti-ai-slop.md (Refero skill) | https://raw.githubusercontent.com/referodesign/refero_skill/f78b4eccf112d7a179b92afeafdd7e8684560ac2/references/anti-ai-slop.md | full |
| S6 | How to keep your website from looking like every other vibe coded website | https://codemyspec.com/blog/vibe-coded-websites-look-the-same.md | snippet |
| S7 | Gemini 3 ... your site doesn't have to look vibe coded (SaaStr) | https://www.saastr.com/gemini-3-solves-one-of-the-biggest-headaches-with-vibe-coding-now-your-site-doesnt-have-to-look-like-it-was-vibe-coded/ | snippet (claim: most tools share one model's taste) |
| S8 | Impeccable anti-patterns; Hallmark catalogue | https://www.mintlify.com/pbakaus/impeccable/concepts/anti-patterns ; https://instagit.com/Nutlope/hallmark/hallmark-anti-patterns-detected.md | snippet (fetch blocked) |
| S9 | AI Slop Fonts and Gradients — 925studios | https://www.925studios.co/blog/ai-slop-design-tells | snippet |
| S10 | Anthropic frontend-design skill (public GitHub repository) | link omitted | snippet (fetch returned 404) |
| S11 | AI design isn't ugly, it's fluent, and that's the problem — UX Collective | https://uxdesign.cc/ai-design-isnt-ugly-it-s-fluent-and-thats-the-problem-131b2f4eb78c | snippet |
| S12 | design-taste skill listing / superdesign listings | https://skillselion.com/skills/h3nryprod01/design-taste | snippet |
| S13 | HN comment: "beige/cream colors, orange accents, and serif typefaces" | https://hn.svelte.dev/item/49117099 | snippet |
| S14 | AI Makes Bad Design Look Good Enough — Built In | https://builtin.com/articles/ai-design-slop-era | snippet |
| S15 | How to detect AI slop in your design (Laith0003 wiki) | https://github.com/Laith0003/ux-skill/wiki/How-to-detect-AI-slop-in-your-design | snippet |
| S16 | gpt-taste SKILL.md | https://raw.githubusercontent.com/mxyhi/ok-skills/main/gpt-taste/SKILL.md | snippet |
| S17 | Can AI design a UI for me? — VP0 (vendor) | https://vp0.com/blogs/can-ai-design-a-ui-for-me | snippet |
| R3 | What is Cosmos, the Pinterest alternative for creatives — Creative Bloq | https://www.creativebloq.com/design/social-media/what-is-cosmos-the-pinterest-alternative-for-creatives | snippet |
| R4 | This app is like Pinterest if it were cooler — TechRadar | https://www.techradar.com/computing/websites-apps/this-app-is-like-pinterest-if-it-were-cooler-and-ad-free | snippet (minimal black-and-white) |
| R5 | Cosmos app review — Wix Studio | https://www.wix.com/studio/blog/cosmos-app | snippet (calm, content takes spotlight) |
| O1 | The long onboarding: a study of 1,460 flows — Mobbin | https://mobbin.com/blog/the-long-onboarding-a-study-of-1-460-flows | snippet (fetch blocked) |
| O2 | Finch onboarding design — ScreensDesign | https://screensdesign.com/articles/finch-app-onboarding-design/ | snippet |
| O3 | Opal onboarding paywall analysis — ScreensDesign; The milestone reveal moment — Opal blog | https://screensdesign.com/articles/opal-onboarding-paywall-analysis/ ; https://opal.so/blog/the-milestone-reveal-moment | snippet |
| O4 | Cal AI case study — Superwall; Cal AI onboarding paywall analysis — ScreensDesign | https://superwall.com/case-studies/cal-ai ; https://screensdesign.com/articles/cal-ai-onboarding-paywall-analysis/ | snippet |
| O5 | Duolingo world character visemes — Duolingo blog | https://blog.duolingo.com/world-character-visemes | snippet |
| O6 | Behind the Design: (Not Boring) Habits — Apple Developer | https://developer.apple.com/news/?id=9ab1g4r3 | snippet |
| O7 | Family wallet UX — lavx news / UX Collective "What makes an app delightful" | https://news.lavx.hu/article/redefining-crypto-ux-how-family-wallet-masters-simplicity-fluidity-and-delight ; https://uxdesign.cc/what-makes-an-app-delightful-cc972ee381d1 | snippet |
| O9 | Behind the Design: Gentler Streak — Apple Developer | https://developer.apple.com/news/?id=3m0ht22s | snippet |
| O10 | Headspace design guide — Blake Crosley; Reteno Headspace flows | https://blakecrosley.com/de/guides/design/headspace ; https://gallery.reteno.com/flows/app-screens-headspace | snippet |
| O12 | Adapty State of onboarding 2026; RevenueCat Everlove experiment | https://adapty.io/state-of-onboarding/report/ ; https://www.revenuecat.com/blog/growth/everlove-onboarding-experiment | snippet |

### What the research says, and how the app uses it
- Mobbin (O1, snippet): average onboarding is about 25 screens; the features that make long flows
  feel short are a progress bar, personal questions, a taste of the product, and a plan built from
  the answers. Our flow is 11 screens and has all four.
- Finch (O2): the companion is there from onboarding; a loading screen has the bird "generating"
  goals; the completion screen has the bird cheering. → Quib is on every onboarding screen, thinks
  while the plan is written, and cheers on "All set".
- Opal (O3): users asked to disable a jarring splash animation. → Nothing blocks input, and Reduce
  Motion holds Quib still.
- Cal AI (O4): quiz → plan generation → paywall with the annual price. → Quiblee asks for the pass
  at the moment a plan is asked for, on the person's own reel. We do not copy the spin-the-wheel
  discount pattern (dark).
- Duolingo (O5): characters built as state machines (pose states plus separate face states). →
  `QMascotPose` names, each mapped to one whole picture (no separate limbs, on the owner's request).
- (Not Boring) Habits (O6): the checkbox is an event, with animation and haptics. → Checking a step
  turns the card bright, draws the check in and plays the `stepDone` haptic.
- Family (O7): bolder animation for rare actions, subtle for daily ones; numbers animate digit by
  digit. → §5.2 rule 5, `QNumberTicker`.
- Gentler Streak (O9): the mascot is present from onboarding onward. Headspace (O10): rounded
  characters with a breathing motion. → Quib's gentle float.
- Adapty / RevenueCat (O12): shorter flows complete more but did not clearly convert better. → We
  keep 15 short screens but make every screen do work, and keep the paywall out of them.
- Cosmos (R3–R5, snippets; cosmos.so itself was not reachable): a minimal black-and-white app where
  the content takes the spotlight. → The UI is gray and recedes; the one gray-blue carries meaning.

### Not reached
cosmos.so, mobbin.com, are.na, savee, siteinspire, godly, awwwards, typewolf, fontsinuse,
itsnicethat, thefountaininstitute.com, dev.to, mintlify.com and cdn.jsdelivr.net were not fetched
(DNS blocked for the first ones tried; per the workspace rule I stopped trying further hosts).
