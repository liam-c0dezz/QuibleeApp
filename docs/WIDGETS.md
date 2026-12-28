# Widgets

Three widgets. Code: `QuibleeWidgets/`. None of this has been run on a device.

## Look

- **Sky behind.** The two Home Screen widgets sit on a sky gradient: the **rain** tone while a step
  is still due today, **clear** otherwise (day done, or nothing planned). The colours repeat
  `QSky.rain` and `QSky.clear` from the app (`WidgetSky` in `WidgetStyle.swift`).
- **One frosted white panel** on that sky holds everything, inset 8pt from the widget's edge
  (`widgetPanel()`; the widgets turn the system content margins off). All text is on the panel, so
  it is always **ink**, whichever sky is behind.
- **Sun yellow means done:** the done check, a done step node, a reached connector.
- **Sky blue** is the step to do now and the open check button.
- **No pictures and no mascot.** The widget target compiles only `QuibleeWidgets` and
  `Quiblee/DesignSystem/Tokens` (see `project.yml`). The picture catalogs (`Mascot.xcassets`,
  `Art.xcassets`) and `QSky` are not in that target, so the widgets cannot load the cloud picture
  and do not reference it. To show it, add the catalog to the widget target in `project.yml`.
- Icons are Heroicons through `QIconView`. Text uses Dynamic Type styles with `minimumScaleFactor`.
- Lock Screen widgets are drawn by the system in its own colours; they set none.

Contrast, as written (not measured on a device): the check mark is always ink, on sun yellow, sky
blue or white. Text on the pale yellow, sky blue and pale blue step nodes is ink.

## Data

All three read the same thing: the app's snapshot file `quiblee-state.json` (an `AppSnapshot`
from QuibleeCore) in the App Group `group.app.quiblee`, through `SnapshotStore.shared().load()`.
`QuibleeTimelineProvider` turns it into a `QuibleeEntry`:

| Entry field | Where it comes from |
|---|---|
| `steps` | `snapshot.agenda(on: today)`: today's steps of every planned reel, earliest first, with done state |
| `reels` | one per reel with steps today; name is `Reel.subject` (the person's note, else the caption), falling back to the plan title; sorted by `Reel.importance` (quiz answer), highest first |
| `streakDays` | `snapshot.totals(on: today).bestRun`: the longest current run of days among today's habits |

The app does not need to write anything new: every field above is already in the snapshot. It
must keep doing two things it does today: save the snapshot to the App Group after every
change, and call `WidgetCenter.shared.reloadAllTimelines()` after saving.

Timeline: one entry now, one at each later step start time today (at most 12), and a refresh
just after midnight. An unreadable file shows the empty state, never stale steps. The widget
gallery and the redacted placeholder use a sample plan (`QuibleeEntry.sample`).

Checking a step from a widget runs `ToggleStepIntent(stepId:)`: it loads the snapshot, toggles
today's check for that step, and saves. WidgetKit then reloads the widget. Values the intent
changes (check marks, counts, step text) are marked `invalidatableContent()`, so they dim until
the new entry arrives.

Tapping anywhere else opens the app on its home screen. The app's only URL route today is
`quiblee://add?url=...` (adding a reel), which does not fit any widget, so the widgets set no
`widgetURL`. If the app adds a route to open a reel's plan, the chain widget should link to it.

## Next step (small)

Shows the one thing to do now, so the person can act without opening the app.

- Normal (rain sky): the reel's name as a small-caps label, the next open step in bold (up to 3
  lines), its minutes, and a sky-blue check button. Tapping it checks the step off.
- Done (clear sky): when every step today is done, "Done for today" and the last finished step,
  struck through, with a sun-yellow check. Tapping the check un-checks it, in case it was a
  mistake.
- Empty (clear sky): no steps today. "Share a reel to Quiblee" and "Its plan shows up here."

## Today's chain (medium)

Shows where the person is in their most important plan.

- Picks the most important reel that still has an open step today (if all are done, the most
  important reel).
- Draws a row of up to four nodes joined by short capsule connectors: the reel node (a pale tile
  with a play icon and the reel's name), then up to three of its steps in plan order, chosen so
  the current step shows with at most one finished step before it.
- A finished node is pale yellow with a sun-yellow check. The current one is sky blue with a white
  check disc. Later ones are pale blue with a faint check. A connector is sun yellow when it leads
  to a finished or the current node, pale blue otherwise.
- Each step node is a button that checks the step off or back on.
- Header: "Today's chain" and "2/5 today", counting every step today across all plans.
- Empty: a placeholder reel node, a connector and "Share a reel to Quiblee".

## Lock Screen

Small enough to read at a glance; step text is `privacySensitive()`, so it is redacted when the
system hides private data on a locked phone.

- Rectangular: "Next step" and "day N" (the run of days, when there is one), then the next
  step in up to two lines. All done: "All done" and "5 of 5 done today". Empty: "Share a reel
  to Quiblee".
- Circular: a capacity gauge of today's progress with "2/5" inside.
- Inline: "Next: <step>", or "All done today", or "Share a reel to Quiblee".

Widget kinds are unchanged (`app.quiblee.next-step`, `app.quiblee.today`,
`app.quiblee.lock-step`), so widgets people have already placed keep working.
