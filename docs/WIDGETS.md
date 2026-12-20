# Widgets

Three widgets, each a small piece of the home map: a reel is a node, its plan's steps are a
chain of nodes to its right, joined by connectors. Code: `QuibleeWidgets/`.

No mascot, no SF Symbols. Icons are Heroicons through `QIconView` (the widget target includes
`Quiblee/DesignSystem/Tokens`). Colours are only `QColor` / `QGradient`: black, white and gray
gradients and the one gray-blue. Text uses Dynamic Type styles with `minimumScaleFactor`.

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

- Normal: the reel's name as a small-caps label, the next open step in bold (up to 3 lines),
  its minutes, and a large gray-blue check button. Tapping it checks the step off.
- Done: when every step today is done, the card turns light (`QGradient.bright`) with dark
  text, shows "Done for today" and the last finished step, struck through, with a filled
  check. Tapping the check un-checks it, in case it was a mistake.
- Empty: no steps today. "Share a reel to Quiblee" and "Its plan shows up here."

## Today's chain (medium)

Shows where the person is in their most important plan, drawn the way the map draws it.

- Picks the most important reel that still has an open step today (if all are done, the most
  important reel).
- Draws a row of up to four nodes joined by short capsule connectors: the reel node (gray tile
  with a play icon and the reel's name), then up to three of its steps in plan order, chosen so
  the current step shows with at most one finished step before it.
- Finished nodes are light, the current one is gray-blue, later ones are dark. A connector is
  lit when it leads to a finished or the current node.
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
