# Quiblee — DESIGN.md

Owner: Design Director. Read BRIEF.md first. This file describes the design as the code in
`Quiblee/DesignSystem/` has it: a light weather design. The app has never been built or run (see
STATUS.md), so everything here describes what the code says, not what has been seen on a phone.

`preview-app/` shows the earlier dark design and is out of date. The weather design was worked out
in a separate web prototype that is not part of this repository.

---

## 1. Thesis (six sentences)

1. **Everything is weather.** A saved reel is a cloud, a plan is the rain that falls from it, a step
   is a drop, and the sky clears as steps get done.
2. **Every screen sits on a sky.** There are nine (`QSky`); the sky is chosen by what is happening,
   so the colour behind a screen always means something.
3. **Text is one ink blue on frosted white cards.** Text placed straight on a sky is ink on the
   light skies and white on the four dark ones.
4. **One accent: sun yellow.** It marks progress, done things and the one offer button. Sky blue
   marks a selection. The main button is ink with white text.
5. **Illustrations are pictures, never drawn in code.** They are Fluent Emoji 3D images, plus the
   app's own cloud pictures for Quib. Small interface icons are Heroicons.
6. **The app is light-mode only** (`UIUserInterfaceStyle: Light` in `project.yml`). There is no dark
   theme.

---

## 2. Tokens

### 2.1 Colour (`QColor`, hex)

Flat colours are for text, icons and small marks. Surfaces use the gradients in §2.2.

| Token | Hex | Role |
|---|---|---|
| `ink` / `textPrimary` | #14203A | All text and icons on cards; the main button's fill |
| `textSecondary` | ink at 70% | Supporting lines |
| `textMuted` | ink at 50% | Placeholders. Too faint for small text that must be read |
| `white` / `slab` | #FFFFFF | White marks and knobs |
| `ground` | #DCE8F7 | Flat stand-in for a light sky (the launch background) |
| `groundDeep` | #B9CDE6 | Pale blue: the off toggle track, the segmented and slider tracks, connectors |
| `slabRaised` | #E3ECF8 | Paler blue: progress tracks, fields inside a white card, the unpicked pass card |
| `mist` | #8C9BB5 | Mid blue-gray |
| `blue` / `blueLight` / `blueDeep` | #8DB8F5 / #5E8FD6 / #3F6FB8 | Sky blue. `blueDeep` is the only one dark enough for small text (links, text cursor) |
| `bright` / `brightLight` / `brightDeep` | #FFC83D / #FFE08A / #F2A91E | Sun yellow. Never used as a text colour: it does not read on a light surface |
| `areaTints` | six soft sky tones | Life areas, with ink text. Areas differ by name first, tint second |

`groundDeep`, `ground` and `slabRaised` were dark in the earlier design and are light blues now.
They must not be used as a dimming layer; a scrim is `QColor.ink.opacity(0.35)`.

### 2.2 Gradients (`QGradient`)

| Token | Colours | Use |
|---|---|---|
| `card` | white at 94% to #F1F6FD at 86% | Frosted cards and rows (a little of the sky shows through) |
| `white` | #FFFFFF to #EEF4FC | Opaque white: sheets, fields on a sky, knobs |
| `blue` | #CFE3FF, #9CC4F2, #7FAEE8 | A picked choice. Ink text |
| `bright` | #FFE08A, #FFC83D, #F2A91E | Progress, done, the offer button. Ink text |
| `ground` | #9CC4F2, #DCE8F7, #F4F8FD | A plain light sky where `QSky` cannot be used |
| `tile(n)` | four soft pairs | Reel tiles, so neighbours differ |

No gradient text and no glow. "Frosted" means the translucent `card` gradient, not a system
material.

### 2.3 Skies (`QSky`, in `Quiblee/DesignSystem/Art/QSky.swift`)

`dawn, clear, overcast, rain, fog, snow, storm, dusk, night`. Each has a top-to-bottom gradient.
`rain`, `storm`, `dusk` and `night` are dark (`isDark`), so text straight on them must be
`sky.onSky` (white); on the others `onSky` is ink. Text on a card is always ink.

- `QSkyBackground(_:clouds:)` paints the gradient, a few slowly drifting clouds (the `QuibCloud`
  picture) and, on rain, storm and snow, falling drops or flakes.
- `.qSky(_:clouds:)` puts a screen on a sky and sets `@Environment(\.qSky)` so its content can
  read `sky.onSky`.

Which sky each screen uses:

| Screen | Sky |
|---|---|
| Home (the sky map), Drift | Rain while drops are due, clear when they are done or nothing is saved; Home is overcast when clouds are only holding |
| Climate | Dusk |
| Onboarding | Each slide has its own |
| Quiz | Overcast while asking, rain while the plan is written |
| Paywall | Dusk |
| Add a reel, Settings, Widgets, Acknowledgements | Clear |
| Widgets (Home Screen) | Rain tone while a step is due, clear otherwise |

### 2.4 Type (`QType`, system fonts only)

| Token | Base size (text style) / weight | Use |
|---|---|---|
| `display` | 48 fixed / heavy | Large headlines |
| `title` | 28 (.title) / bold | Screen and sheet titles |
| `headline` | 20 (.title3) / semibold | Row titles, buttons |
| `body` | 16 (.callout) / regular | Copy |
| `bodyStrong` | 16 (.callout) / semibold | Step titles, chips, the speech bubble |
| `caption` | 13 (.footnote) / medium | Supporting lines |
| `label` | 11 (.caption2) / semibold, monospaced, uppercased | Small structural labels |
| `mono` | 15 (.subheadline) / medium, monospaced | Numbers, times, counts |
| `numeral` | 64 fixed / black, monospaced | The importance number |

Text-style tokens scale with Dynamic Type. Sentence case; uppercase only in `label`.

### 2.5 Spacing and shape

`QSpace`: `xxs 2 · xs 4 · s 8 · m 14 · l 22 · xl 34 · xxl 52 · xxxl 84`. Side margin 22. Padding
inside a card is 18 on every side, 14 for small cards.

`QRadius`: `slab` 20 (cards), `card` 22 (sheets), `pill` 999 (buttons, chips, toggles, bars). Rows
use 16 to 18. All corners are continuous.

### 2.6 Elevation

A card is a frosted gradient on one soft ink-tinted shadow. Selection is a change of surface: a
picked answer turns sky blue; the picked pass card gets a sun-yellow outline and a pale yellow fill.

---

## 3. Pictures

### 3.1 The rule

**No illustration is made of drawn shapes.** A picture on screen is one of:

- `QArtView(_:size:)`: an illustration from `QArt` (`reels, send, umbrella, hourglass, compass,
  clock, link, sunCloud, rainbow`). Each is a Fluent Emoji 3D image (Microsoft, MIT licence) stored
  in `Quiblee/DesignSystem/Art/Art.xcassets`. It floats slowly and stands still with Reduce Motion.
- `Image("QuibCloud")`: the plain cloud, used for saved reels, the drifting clouds in a sky and the
  "writing your plan" moment.
- `QMascot`: Quib, the cloud with a face, one whole stored picture per pose
  (`Quiblee/DesignSystem/Mascot/Mascot.xcassets`).

The cloud pictures are the app's own images, not part of Fluent Emoji. Rain drops and snow flakes
in a sky are small capsules; they are weather, not illustration. Shapes are still used for
interface parts: cards, buttons, tracks, the speech bubble and its pointer.

### 3.2 Quib

Quib is a cloud. He leads onboarding and makes short visits on Home after something happens. He
is **not** permanently on any screen after onboarding, and not at all on the paywall, the quiz,
Add a reel, Settings, the share sheet or the widgets. `QSpeechBubble` is frosted white with ink
text, so it reads on every sky.

### 3.3 Icons

Heroicons, 24px solid, stored as path data (`QIconPaths.swift`) and drawn by `QIconView`. No SF
Symbols. Licences for both the icons and the illustrations are in `docs/THIRD_PARTY.md` and in the
app under Settings > Acknowledgements.

---

## 4. Components (`Quiblee/DesignSystem/Components/`)

| Component | What it is |
|---|---|
| `QPillButton` | The button. `primary`: ink with white text. `accent`: sun yellow, for the one offer button. `secondary`: frosted white. `quiet`: plain text |
| `QCircleButton` | A round 44pt icon button on a white disc: close, back, steppers |
| `QSlab` / `qSlabBackground` | The frosted card |
| `QProgressBar` | A capsule on a pale blue track; sun yellow for progress |
| `QNumberTicker` | A number that rolls digit by digit |
| `QSlider` | A chunky slider on a pale blue track with a mid-blue fill |
| `QToggle` | Off: pale blue track. On: ink track. White knob |
| `QChip`, `QSegmented` | A selectable pill (picked is sky blue) and a segmented control (white capsule on a pale blue track) |
| `QToast` | A frosted card that drops in from the top |
| `QBottomSheet` | A white card rising from the bottom over an ink scrim at 35% |
| `QMascot`, `QMascotTalk`, `QSpeechBubble` | Quib and his bubble |
| `QReelTile`, `QGround` | A soft sky-toned reel tile; the default clear-sky background |

All of these read on a white card and on a light sky.

---

## 5. Screens covered by this pass

| Screen | Look |
|---|---|
| Paywall | Dusk sky. An umbrella picture (a rainbow once Drizzle is used up) floats above one frosted sheet with the headline, the Monthly/Yearly switch and the Drizzle and Downpour cards. On a white bar at the bottom: the sun-yellow offer button, "Not now", and Restore, Terms, Privacy |
| Quiz | Overcast sky. Question on the sky, a frosted meter card (ink number, sun-yellow bar), answers as frosted cards, the picked one sky blue. While the plan is written the sky turns to rain, with the cloud picture and a sun-yellow bar |
| Add a reel | Clear sky. The link picture, two white fields, the ink "Save as a cloud" button |
| Settings, Widgets, Acknowledgements | Clear sky, frosted cards |
| Share sheet | A white card over an ink scrim; the "send" picture when saved |
| Widgets | A sky behind one frosted panel; see `docs/WIDGETS.md` |

Home, Drift, Climate, Onboarding, the plan screen and the focus sheets follow the same rules; their
own files describe them.

---

## 6. Motion and haptics

Motion tokens are in `QMotion` (`snap`, `spring`, `bouncy`, `heavy`, `drift`, `settle`, `reveal`,
`monument`, `stagger`). Rules:

1. Only the sky moves by itself (clouds drift, rain and snow fall, illustrations float). Cards and
   Quib move when the person acts.
2. Small things snap, cards are heavier, full-screen changes are slowest.
3. Everything is a spring or state-driven; nothing blocks input.

**Reduce Motion:** every token becomes a short cross-fade (`QMotion.reduced`); clouds stand still,
nothing falls, illustrations do not float, Quib holds his pose, and transitions that slide become
fades. Nothing that carries meaning is removed.

Haptics go through `QHaptics`; the vocabulary is in `docs/HAPTICS.md`. Settings can turn them off.

---

## 7. Ban list from the earlier dark design (not revised)

**Read this first.** The list below was written for the earlier black-and-gray design and has not
been redone for the weather design. It is kept because the research and most of the rules still
apply. Where an item describes the look, sections 1 to 6 above are what is true now. Items known
to be wrong as written: 1, 2, 8, 9, 11, 12, 13, 14, 16, 18, 21, 24, 53, 62, 63, 64, 67, 79, 80,
87, 92, 95, 97, 105, 108, 109, 110, 112, 115, 129 and 130. In particular the weather design now
uses, on purpose, four things the list warns about: gradient sky backgrounds, frosted cards, a set
of 3D illustrations, and a sky that keeps moving.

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

## 8. Sources (for section 7 and the onboarding research)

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
