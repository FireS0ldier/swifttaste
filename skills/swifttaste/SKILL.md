---
name: swifttaste
description: Design direction for SwiftUI apps. Shows one screen as four real, running designs (basic, pro, bold, wild), locks the chosen style in swifttaste.json and checks every later screen against it in the Simulator. Use when someone builds, designs, restyles or polishes an iOS or iPadOS screen in SwiftUI, says an app looks generic, boring, ugly or AI-generated, asks for design options, or gets such an app ready for the App Store.
---

# SwiftTaste

Coding agents default to one look: gray rounded cards, an SF Symbol beside every title, a different color per number. This skill replaces the default with a choice the person makes by looking at real screens.

`TASTE` below stands for `python3 "<this skill's folder>/scripts/taste.py"`. Write it out in every command; a shell variable with a space in it fails in zsh.

## Which step applies

- `swifttaste.json` exists in the project: the style is decided. Go to **4. Build with the lock**.
- No file, and the request is about how a screen looks: start at **1**.
- The app is about to be released, or App Review has asked for something: do **5. Before the App Store**, whatever else the request needs.
- The person only wants a review: run `TASTE check <source folder>`, take screenshots, report. Change nothing.

## 1. Understand the screen

Read the screen's code and answer in writing, one line each:

1. Who opens it, and what do they need in the first two seconds?
2. Which single number, object or action matters most?
3. What must stay reachable (every action and destination the current screen has)?
4. Which rules does the project already have (CLAUDE.md, AGENTS.md, brand colors)? They win over this skill. If a rule asks for calm and level 3 or 4 breaks it, build the level anyway, because it is only a proposal, and say which rule it breaks when you show it.
5. What does the app do when it starts (`App.init`, app delegate)? Opening a store, the keychain, iCloud or a network service there decides how the lab has to start.

Take a "before" screenshot. Ask a question only if the answer changes the design.

## 2. Build four levels

Read [references/levels.md](references/levels.md) and [references/generic-look.md](references/generic-look.md) first. Set up the lab from [references/lab.md](references/lab.md) so the real screen and its data stay untouched.

The four levels are a ladder of courage, never of quality:

| Level | Promise |
|---|---|
| 1 Basic | Plain iOS, done carefully |
| 2 Pro | What a senior product designer would ship |
| 3 Bold | One memorable idea carries the screen |
| 4 Wild | You would show it to a friend, and it still works |

All four show the same data and the same actions, and all four must be good enough to ship. If the current screen has no main action, make the most used way onward the visible one, in every level. If a level looks ugly or costs legibility, it is unfinished, not brave.

## 3. Look, fix, show

```bash
TASTE shoot --bundle-id <id> --device <udid> --levels before,basic,pro,bold,wild --variants light,dark,large,empty,bottom,large+bottom --clock 9:41 --out <folder>
TASTE sheet <folder>/levels.png "<folder>/before-light.png=Before" "<folder>/basic-light.png=1 Basic" "<folder>/pro-light.png=2 Pro" "<folder>/bold-light.png=3 Bold" "<folder>/wild-light.png=4 Wild"
```

`bottom` shows the end of a scrolling screen, `fill50` a value at 50 %. Join variants with `+`. `shoot` waits until the screen stands still and restores the Simulator's settings. More launch arguments for the app go after `--`.

Then measure the buttons and check that movement really stops for people who ask for that:

```bash
TASTE targets --bundle-id <id> --device <udid> --levels basic,pro,bold,wild
TASTE shoot --bundle-id <id> --device <udid> --levels bold,wild --variants still --out <folder>
```

`targets` lists buttons smaller than 44 by 44 points. It sees what is loaded, so rows further down in a lazy list are missing. `still` turns on Reduce Motion while shooting.

If an iPhone Duo simulator is available (`xcrun simctl list devices available`), shoot `light,large,empty,bottom` there too, once closed and once open, into two folders. `shoot` finds the display that is on. It cannot fold the phone: use a simulator tool that can, or ask the person to fold it in the Simulator, and leave it the way it was. Without a Duo, say in the report that it was not checked.

Open every screenshot and look at it. Fix and shoot again until this list is clean:

- nothing cut off, overlapping or hidden behind the tab bar
- the empty state looks intended and names the next step
- the primary action is visible in light, dark and empty
- large text wraps at words and never hides a number
- text contrast is at least 4.5:1, or 3:1 for large text (`TASTE contrast <fg> <bg>`)
- three- and four-digit numbers, and longer languages such as German, both fit
- level 4, and every graphic that grows with a value, holds at `fill0,fill50,fill100` and above the goal, for example `fill115`
- wide displays use the room instead of stretching rows, and backgrounds have no hard edge beside the status bar
- every button does what it did before. Tap each kind of control once, also while something moves: some crashes only show up then
- settings changed while tapping are reset before the next screenshots (reinstall the app)

Then show the person the sheet and ask which level they want. Mixing is fine ("Pro, with the header from Bold"). Say which one you would pick and why, in one sentence. Do not pick for them.

## 4. Build with the lock

Once they have chosen, write `swifttaste.json` in the project root as described in [references/taste-file.md](references/taste-file.md), then run `TASTE validate`.

From then on, for every screen:

1. Read `swifttaste.json` before writing any view.
2. Use only its colors, radii and type. Reuse the signature where it helps; do not repeat it on every screen.
3. Run `TASTE check <source folder>`, also after changes made through the shell, which the hook does not see. Look yourself at what it lists as not checked. Fix errors. Judge warnings: fix them or say why they stay.
4. Take light, dark, large, empty and bottom screenshots, and look at them.

If a skill that reviews SwiftUI code is installed, for example [swiftui-pro](https://github.com/twostraws/SwiftUI-Agent-Skill), run it on the files you changed before you finish. It covers what SwiftTaste does not: outdated API, data flow, performance. For looks, the person's choice and `swifttaste.json` win over its general advice. Do not install it yourself; mention it once if it is missing.

If a screen needs something the lock does not allow, change the file on purpose and tell the person. Never drift silently.

Remove the lab and the unused levels when the person is done choosing.

## 5. Before the App Store

As soon as the person talks about releasing, submitting or answering App Review, ask them for a screen recording from their own iPhone or iPad. Ask even if they did not mention it. App Review often wants one for a new app ("Information Needed", guideline 2.1), and then the app waits until they answer.

You cannot make this recording: the Simulator does not count. Tell them how:

1. Install the build they want to submit on their device.
2. Turn on Do Not Disturb and use sample data, so nothing private is visible.
3. Start Screen Recording in Control Center, then open the app from the Home Screen.
4. Show the main path from start to finish, then sign-in, permission requests, purchases and account deletion, if the app has them.
5. Stop, watch it once, and keep the file.

Offer a short shot list for their app, in order, with what to tap. They attach the video in App Store Connect under App Review Information, or to their reply to App Review. Never upload or send it for them without their yes.

If the app needs extra hardware, Apple asks for a filmed video of the device working with that hardware instead of a screen recording.

Say "App Review may ask for this", not "Apple requires it": no published rule demands it from every app.

## Report

Say what changed, attach the before/after sheet, and name what you did not check. A Simulator screenshot is not a test on a device.
