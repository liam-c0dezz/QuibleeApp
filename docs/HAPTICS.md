# Haptics

Every haptic goes through `QHaptics.shared.play(_:)` (or `.qHaptic(_:trigger:)` on a view) with a
`QHaptic` case. Code: `Quiblee/DesignSystem/Motion/QHaptics.swift` and `QHapticPatterns.swift`.

## The vocabulary

Use the named moment, not a plain feel, whenever one fits. Each moment has one meaning, so the
person learns what a buzz means without looking.

| Moment | Case | Feel | Use it when |
|---|---|---|---|
| Navigation | `.navigate` | light tap | moving to another screen, opening or closing a sheet, tab or menu |
| Choosing | `.select` | selection tick | picking one option in a list or quiz, each step of a slider or picker |
| Reel lands | `.reelLanded` | soft thud | a shared reel appears on the map as a new node |
| Plan ready | `.planReady` | rising swell that lands on a firm tap | a plan has been written and its steps appear |
| Step done | `.stepDone` | crisp double tap | a step is checked off |
| Celebration | `.celebrate` | two strong beats and a shimmer | the last step of a whole plan, or of the whole day, is checked |
| Refused | `.warning` | system warning | a shared link is not a reel, or the person taps a locked (waiting) plan |
| Timer minute | `.timerMinute` | gentle light tick | each full minute of the focus timer |
| Node picked up | `.nodePickUp` | rigid tap | a node on the map is lifted for dragging |
| Node dropped | `.nodeDrop` | firmer rigid tap | a dragged node is set down in its new place |

Rules of thumb:

- One haptic per action. If a check also finishes the plan, play `.celebrate` instead of
  `.stepDone`, not both.
- Never play a haptic for something the person did not do (a sync finishing, a timer
  starting by itself). The timer tick is the one exception, and it is gentle.
- Before a moment you can see coming, call `QHaptics.shared.prepare(_:)` so it fires without
  delay: on drag start for `.nodeDrop`, when the focus timer starts for `.timerMinute`.

## Older names

These still work and keep their feel. Prefer the moment on the right in new code.

| Case | Feel | Prefer |
|---|---|---|
| `.tap` | light tap | `.navigate` |
| `.soft` | soft tap | `.select` or `.navigate` |
| `.rigid` | rigid tap | `.nodePickUp` / `.nodeDrop` |
| `.heavy` | heavy tap | a named moment |
| `.success` | system success | `.stepDone` or `.planReady` |
| `.error` | system error | `.warning` for refusals; `.error` only for a real failure |
| `.reelSaved` | soft thud, same as `.reelLanded` | `.reelLanded` |
| `.streakKept` | celebration, same as `.celebrate` | `.celebrate` |
| `.slabDrop` | heavy thud | `.nodeDrop` |
| `.quizTick` | light, crisp tick | `.select` |

## How it plays

- Simple feels use UIKit generators that are created once and kept prepared:
  `UIImpactFeedbackGenerator` (light, soft, rigid, heavy), `UISelectionFeedbackGenerator` and
  `UINotificationFeedbackGenerator`.
- `.reelLanded`, `.reelSaved`, `.stepDone`, `.planReady`, `.celebrate`, `.streakKept`,
  `.slabDrop` and `.quizTick` play a Core Haptics pattern when the device supports it, and fall
  back to the nearest UIKit feel when it does not.
- Small ticks (`.tap`, `.navigate`, `.select`, `.soft`, `.quizTick`, `.timerMinute`) are
  limited to one every 80 ms, so a fast slider does not buzz continuously. Bigger moments are
  never dropped.

## Turning haptics off

Settings stores the choice in `UserDefaults` under `QHaptics.settingKey` (`"haptics.on"`) and
sets `QHaptics.shared.isEnabled`. `QHaptics` also reads the stored value when it is first
created. When off, `play` and `prepare` do nothing. The system's own "System Haptics" switch
also silences everything.
