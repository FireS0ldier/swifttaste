# The generic look, and what to do instead

One of these alone is fine. Three on the same screen, and it looks like every other generated app.

| Tell | Why it happens | Instead |
|---|---|---|
| A stack of equal rounded cards | Safe for any content | Decide what matters, make that large, group the rest with space |
| SF Symbol beside every title | Fills the empty corner | Keep an icon only if it is faster to read than the word |
| A new color for every number | Looks lively | One accent; difference comes from size and weight |
| Purple to blue gradient | Common in training data | A color with a reason in this app |
| Glass or material on content | New in iOS, so it gets used | Leave glass to bars and controls |
| Title that names the screen type ("Dashboard") | Copied from the code | Say what it is for the person ("Today") |
| Emoji as icons | Quick color | SF Symbols or nothing |
| Three metrics in three equal columns | Default grid | Rank them; the third may not belong here |
| Cream background, serif title, terracotta | The usual "tasteful" escape | Derive the palette from the subject |
| Near-black with one neon accent | The usual "pro" escape | Same |

`taste.py check` finds some of these in code. It counts cards per file, so a stack spread over several files goes unnoticed. It cannot judge taste. Looking at the screenshot is the real test.

## Copy

- Say what the number means for the person: "740 ml to go", not "Water: 1,260 / 2,000".
- A button names what happens: "Start recording", not "Go".
- An empty state says what to do next.
