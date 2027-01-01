# SwiftTaste

**Stop shipping AI-looking iOS apps.** SwiftTaste is a Claude Code plugin that shows you one screen as four real SwiftUI designs, from basic to wild. You pick one by looking at it. The style is locked, and every later screen is checked against it.

<img src="docs/levels.png" alt="The same water tracker five times: the generic version, then Basic, Pro, Bold and Wild">

All five are the same app with the same data, running in the iOS Simulator. The first one was written on purpose to show the generic look: gradient, cards, an icon on everything. You can open the code in [examples/Sip](examples/Sip).

## Install

In Claude Code:

```text
/plugin marketplace add FireS0ldier/swifttaste
/plugin install swifttaste@swifttaste
```

Then open your app's folder and ask:

```text
Use SwiftTaste to redesign my home screen
```

You need macOS with Xcode and an iOS Simulator. `check`, `contrast` and `validate` also run on Linux.

## How it works

1. **Four levels.** The agent builds your screen four times, with your content and your actions. Your real screen stays untouched.

   | Level | What you get |
   |---|---|
   | 1 Basic | Plain iOS, done carefully |
   | 2 Pro | What a senior product designer would ship |
   | 3 Bold | One memorable idea carries the screen |
   | 4 Wild | You would show it to a friend, and it still works |

2. **You choose** from real screenshots. Mixing is fine: "Pro, with the header from Bold".
3. **The choice is locked** in [`swifttaste.json`](skills/swifttaste/references/taste-file.md): colors, corner radii, contrast rules and the one idea behind the design.
4. **Drift gets caught.** When the agent edits a Swift file and leaves the locked style, a hook tells it right away. Projects without a `swifttaste.json` are left alone.

When you get the app ready for the App Store, SwiftTaste also asks you for a screen recording from your own device and tells you what to show. App Review often wants one for a new app.

## The checker

It is one Python file without dependencies, and it works without an agent:

```bash
python3 skills/swifttaste/scripts/taste.py check path/to/App
```

| Rule | Finds | With lock | Without lock |
|---|---|---|---|
| T001 | Color written as hex or numbers that is not in the lock | error | – |
| T002 | System color that is not in the lock, or four or more vivid colors | error | warning |
| T003 | Purple to blue or pink gradient | warning | warning |
| T004 | Four or more rounded cards in one file | warning | warning |
| T005 | Corner radius that is not in the lock, or more than three different ones | error | warning |
| T006 | Fixed font size that ignores Dynamic Type | warning | warning |
| T007 | Emoji in interface text | warning | warning |
| T008 | Icon-only button without an accessibility label | warning | warning |
| T009 | Light/dark `UIColor` closure that can crash with main-actor default isolation | warning | warning |
| T010 | Endless animation in a file that never asks for Reduce Motion | warning | warning |

Other commands: `contrast`, `validate`, `shoot` (screenshots of all levels in light, dark, large text, empty, scrolled to the end, with Reduce Motion or at any fill level), `targets` (measures every button and names those below 44 by 44 points) and `sheet` (places them side by side). Run any of them with `--help`.

`shoot` also works on the folding iPhone Duo: it finds the display that is on. Shoot once closed and once open to see both.

<img src="docs/duo.png" alt="Pro, Bold and Wild on the inner display of iPhone Duo">

## Goes well with

[SwiftUI Pro](https://github.com/twostraws/SwiftUI-Agent-Skill) by Paul Hudson reviews SwiftUI code: outdated API, data flow, performance. SwiftTaste decides how the screen looks. If both are installed, SwiftTaste asks for that review at the end. It is optional.

## What it does not do

- It cannot measure taste. The checker reads source text and finds known patterns. The choice is yours.
- It reads Swift with regular expressions, not a compiler, so it can miss things or be wrong. Sizes and colors set through variables are listed as not checked. Add `// swifttaste:ignore T001` to a line to allow an exception.
- The hook sees files the agent edits with its editing tools, not changes made through the shell. Run `check` for those.
- Screenshots and button sizes come from the Simulator. Test on a device before you ship.

## Contributing

New rules, levels for other kinds of screens and example apps are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). SwiftTaste is an independent project and is not affiliated with or endorsed by Apple or Anthropic. Swift, SwiftUI, Xcode and iOS are trademarks of Apple Inc.
