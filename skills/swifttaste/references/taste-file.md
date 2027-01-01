# swifttaste.json

The lock. It lives in the project root and is short enough to read before every screen.

```json
{
  "version": 1,
  "level": "pro",
  "idea": "The day is one glass. Every drink is a layer, the first one at the bottom.",
  "signature": "Drawn glass with a label beside every layer",
  "colors": {
    "paper":  { "light": "#FFFFFF", "dark": "#0E1112" },
    "ink":    { "light": "#121617", "dark": "#F0F3F4" },
    "accent": { "light": "#0B6E8A", "dark": "#55BBD6" }
  },
  "systemColors": ["white", "black", "clear", "primary", "secondary"],
  "radii": [3, 26],
  "contrast": [
    { "text": "ink", "on": "paper", "min": 4.5 },
    { "text": "accent", "on": "paper", "min": 4.5 }
  ],
  "never": ["Cards", "Icons beside section titles"]
}
```

| Field | Checked by `taste.py` |
|---|---|
| `version`, `level` | must be `1` and one of `basic`, `pro`, `bold`, `wild` |
| `colors` | hex colors in Swift code must be listed here |
| `systemColors` | named colors such as `.orange` must be listed here |
| `radii` | literal corner radii must be listed here; an empty list allows none, leaving the key out turns the check off |
| `contrast` | each pair is measured in light and dark |
| `idea`, `signature`, `never` | read by the agent, not checked |

Put `// swifttaste:ignore T001` at the end of a line to allow one exception, with a reason next to it.
