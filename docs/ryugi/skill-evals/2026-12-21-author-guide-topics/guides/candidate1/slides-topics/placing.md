## Placing blocks freely

A layout arranges a slide for you. When a slide must sit exactly as drawn, put `free="true"` on it: every block it holds, inside a `<col>` too, then takes `x`, `y` and `w` in slide pixels of the 1280×720 canvas, and `h` when its height matters (pictures, embeds, diagrams). The layout stays named, so its type sizes still apply, and removing `free` with the coordinates brings the layout back. A block on a free slide without `x`, `y` and `w` is reported, and so are coordinates on a slide that is not free. Later blocks sit on top of earlier ones.

```xml
<slide id="library" layout="two-cols" free="true">
  <h2 id="b4k2qz" x="96" y="80" w="520">The library</h2>
  <col>
    <p x="96" y="180" w="420" align="center" color="muted">Every artifact, one server.</p>
  </col>
  <col>
    <img x="640" y="120" w="560" h="380" src="assets/library.png" alt="The library page" frame="true"/>
  </col>
</slide>
```

- `align="left|center|right|justify"` and `color` work on text blocks on any slide. `color` takes a theme colour, `ink|muted|faint|accent|info`, which follows the theme and its light and dark appearances, or a fixed `#RRGGBB` / `#RRGGBBAA`, which does not. Prefer the theme colours.
- On a free slide, `w="fill"` stretches a block from its `x` to the right safe margin, and a text block may take `h`: what does not fit is clipped, unless the block also has `fit="shrink"`, which shrinks its text until it fits.

### Look attributes

Your human partner tunes blocks in the viewer's tweak panel. Each setting is one attribute on the block, on any slide; `check` reports a value outside its range and an attribute on a block that does not take it.

| Attribute                   | Blocks                                         | Value                                                                                 |
| --------------------------- | ---------------------------------------------- | ------------------------------------------------------------------------------------- |
| `size="32"`                 | text                                           | font size, 8–400 px                                                                   |
| `weight="600"`              | text                                           | 100–900 in steps of 100                                                               |
| `font="Avenir Next"`        | text                                           | `mono` or a font name; a font missing on another machine falls back to the theme font |
| `leading="1.4"`             | text                                           | line height, 0.8–3                                                                    |
| `tracking="-0.5"`           | text                                           | letter spacing, -20–100 px                                                            |
| `pad="16"`                  | text, table, codeblock, code, alert, big, fact | padding, 0–200 px                                                                     |
| `fill="surface"`            | all but hr, icon and html                      | a theme colour (`surface`, `paper`, `ink`, `muted`, `faint`, `accent`, `info`) or hex |
| `opacity="80"`              | all but html                                   | 0–100                                                                                 |
| `radius="12"`               | all but hr, icon and html                      | 0–360 px                                                                              |
| `border="solid"`            | all but hr, icon and html                      | `solid`, `dashed` or `dotted`, 1 px in the theme's rule colour                        |
| `shadow="0 8 24 #00000040"` | all but hr, icon and html                      | x, y, blur in px and a colour                                                         |

```xml
<slide id="promise" free="true">
  <p x="96" y="180" w="fill" h="120" fit="shrink" size="32" weight="600" fill="surface" radius="12" pad="16">Every artifact, one server.</p>
</slide>
```

These are deliberate choices: keep these attributes when you rewrite a block, unless changing them is the point.

- An `id` on a block (short text without spaces, slashes or quotes) is how the viewer and comments know that block again. Your human partner's edits give blocks ids: keep every block id when you rewrite a slide, as you keep slide ids.
