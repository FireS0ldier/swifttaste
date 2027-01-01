# Changelog

## 0.3.1

- Before a release, SwiftTaste asks you for a screen recording from your own device, because App Review often wants one for a new app.
- The example app has new Pro, Bold and Wild designs, all drawn in code: a glass whose layers are your drinks, a climb to the summit, and digits that fill up.
- The level guide asks for a picture drawn from the app's subject from Pro upward, and for a thumbnail test.
- An empty `radii` list in `swifttaste.json` now allows no corner radius. Before, it turned the check off.
- The README says plainly that the "Before" screen was written on purpose.

## 0.3.0

- `shoot` works on the folding iPhone Duo. It finds the display that is on.
- `targets` measures every button in the running app and names those below 44 by 44 points.
- `shoot --variants still` takes screenshots with Reduce Motion on and tells you if something still moves.
- New rule T010: endless animation in a file that never asks for Reduce Motion.
- If SwiftUI Pro is installed, SwiftTaste asks for its code review at the end.
- The example app uses the room on wide displays and keeps its main button in reach with large text.

## 0.2.0

- First public version: four levels from basic to wild, the locked style in `swifttaste.json`, the checker, and the hook that reports drift.
