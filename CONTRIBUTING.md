# Contributing

Small pull requests are the best ones. You do not need to ask first for a fix, a new rule or a better sentence. For something bigger, open an issue so nobody builds the same thing twice.

## Good first contributions

- **A false alarm.** Paste the Swift line that was reported wrongly into an issue, or add it as a test.
- **A new rule.** A pattern you keep seeing in generated apps that can be found in source text.
- **An example app** with a different kind of screen, such as a list, a form or onboarding.
- **Support for another agent.** The skill is plain Markdown and the checker is a command line tool.

## Run the tests

```bash
python3 -m unittest discover -s tests
```

Python 3.9 or newer, no packages. The screenshot tests run on macOS only.

## Add a rule

1. Take the next free number and add the pattern to `check_source` in `skills/swifttaste/scripts/taste.py`.
2. Add one test that it finds and one that it leaves alone.
3. Add a row to the table in `README.md`.

A rule is a **warning** if good apps sometimes do it. It is an **error** only if it breaks the project's own `swifttaste.json`. The message says what to do instead.

## Change the example app

Open `examples/Sip/Sip.xcodeproj`, or build it from the command line:

```bash
xcodebuild -project examples/Sip/Sip.xcodeproj -scheme Sip -destination "generic/platform=iOS Simulator" build
```

Choose a level with the launch argument `-swifttaste basic`, `pro`, `bold`, `wild` or `before`. Without it, the finished app starts. If a screen changes, attach a screenshot to the pull request.

Only contribute code, images and fonts you have the rights to. No screenshots with real personal data.

Contributions are published under the [MIT license](LICENSE).
