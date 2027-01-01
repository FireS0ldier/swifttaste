# The four levels

Same data, same actions, same care. What rises is how much the screen dares.

| | 1 Basic | 2 Pro | 3 Bold | 4 Wild |
|---|---|---|---|---|
| Structure | System containers | One continuous surface | A scene from edge to edge, calm text on it | The whole screen is the idea |
| Hierarchy from | Order and text styles | Type size, spacing, alignment | One large data graphic | A metaphor the data drives |
| Color | System colors, one tint | Neutral, one own accent | A scene with a reason | Two strong colors, inverted |
| Main graphic | One bar | One object from the subject, drawn exactly | A full scene the data moves through | The screen itself |
| Motion | System only | System only | One entrance at most | Continuous, stops with Reduce Motion |
| Risk | Forgettable | Too quiet | Hero steals space | Legibility |

The table describes the main graphic. Data the current screen shows elsewhere, such as a week of small bars, stays in every level.

## Draw something

From Pro upward every level needs a picture drawn from the app's subject. Bigger type and a new background color are not a design. The step from the old screen has to be obvious at first glance.

1. List the real things in the subject: the glass, the route, the pan, the shelf. Pick one that can carry the data.
2. Let the data shape the drawing. Each entry is a layer, a stop or a piece, so chart and list become one.
3. Draw it in `Canvas` or with `Path`, without image files. Give it light from one side, a shadow, an edge, and two or three tones per surface. Flat shapes in one color look like placeholders.
4. Spend the time here. Take a screenshot, look at it at full size, name the weakest part, fix it, and repeat at least three times.
5. Use scattered values for bubbles, stars or leaves, computed from the index so they stay put. Regular steps show as lines.

Thumbnail test: shrink the sheet until text is unreadable. Each level must still be recognizable by shape and color alone, and nobody should mistake Pro for the old screen.

## 1 Basic

Use what iOS gives you and do it properly: navigation title, grouped background, text styles, one tint. The work is in deciding what comes first and what to leave out. Merge cards that belong together. Remove icons that repeat the word beside them.

## 2 Pro

No cards. Group with space and hairlines. One drawn object from the subject carries the day, exact enough to read values from it. One number is clearly the largest; everything else has two sizes at most. Each small graphic answers a question ("which meal was the big one?", "am I getting more regular?"). Color belongs to the data, not to decoration; text and buttons stay neutral. Tight tracking on large numerals, monospaced digits wherever numbers change.

## 3 Bold

Find the one thing that is true only for this app and make it the hero: a climb to the goal, the shape of a route, the rhythm of a week. Build it as a scene with depth: far, middle, near. Color needs a reason you can say aloud ("it is 5 pm, so the sky is at dusk"). Text on the scene is as calm as level 2 and stands on a quiet area with enough contrast.

If you could swap the app's name and the hero would still fit, look for a better idea.

## 4 Wild

Turn the screen into the thing it describes: a glass that fills, a table you clear, a map you uncover. Then protect it:

- Text stays readable at every data value. Test 0 %, 50 %, 100 % and above the goal (`shoot --variants fill0,fill50,fill100,fill115`).
- Small text never sits across a moving edge. Large numerals may.
- Buttons stay where people expect them and are at least 44 by 44 points.
- Negative tracking clips the right edge of the last digit. Give the last digit normal tracking.
- With Reduce Motion the picture stands still. With accessibility text sizes a calmer, scrolling version appears.

## Wide and short displays

iPhone Duo has a short outer display and a wide inner one, and iPad windows come in every size. The same screen has to hold on all of them, in every level.

- Choose the layout by the space there is (`horizontalSizeClass`, `ViewThatFits`, an adaptive grid), never by device name or orientation.
- Use extra width to show more side by side. Do not stretch: a label and its number at opposite edges of a wide display no longer read as one line.
- Status bar and toolbar may sit at the side. Backgrounds reach under them (`ignoresSafeArea(edges: .horizontal)`), text and buttons do not. A colored hero that stops at the safe area leaves a hard edge.
- The outer display is short. The main action must be reachable there without hunting, also with large text.
- Folding must not lose anything: no action, no entry half typed, no selection.

## Ladder test

Put the four side by side and check:

1. Does each step look like more courage, not like a different app category?
2. Would you be fine shipping any of them?
3. Cover the labels. Can someone put them in order?

If two levels look alike, the higher one is missing its idea. If a level only shouts louder with color, go back to structure.
