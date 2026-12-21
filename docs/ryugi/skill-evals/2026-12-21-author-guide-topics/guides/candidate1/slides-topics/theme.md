## Theme, motion and glow

Change the look for the whole deck with one `<theme>` before the first slide. `name` picks the theme: `paper` (the default: warm paper, one seal-coloured accent, glow) or `mono` (black on white, monospace labels, emphasis by weight, no glow). `appearance` is `light`, `dark` or `auto`; `auto`, the default, follows the system of whoever opens the deck and prints light, so write `light` or `dark` when the room decides. Every other attribute overrides one variable of the theme, in both appearances. A deck that sets its own `paper`, `surface` or `ink` is `light` unless it names an appearance: those colours suit one appearance only. Do not restyle slide by slide.

```xml
<deck title="Retry policy">
  <theme name="paper" appearance="dark" accent="#0a7cff" transition="slide-left" fragment="rise" glow-opacity="0.6"/>
  <slide id="cover" layout="cover" transition="fade" glow="top-right" glow-seed="launch">
    <h1>Retry policy</h1>
  </slide>
</deck>
```

| `<theme>` attribute           | Values                                                       | Paper                           |
| ----------------------------- | ------------------------------------------------------------ | ------------------------------- |
| `paper`, `surface`            | the slide's background, and that of code and cards           |                                 |
| `ink`, `ink-2`, `ink-3`       | text, secondary text, labels                                 |                                 |
| `accent`, `on-accent`, `info` | the accent colour, text on it, and the second accent         |                                 |
| `rule`, `rule-strong`         | hairlines                                                    |                                 |
| `font`, `font-mono`           | font families                                                |                                 |
| `transition`                  | `view`, `fade-out`, `fade`, `slide-left`, `slide-up`, `none` | `view`                          |
| `transition-duration`         | a time                                                       | `500ms`                         |
| `transition-blur`             | a length                                                     | `5px`                           |
| `fragment`                    | `blur`, `fade`, `rise`                                       | `blur`                          |
| `fragment-duration`           | a time                                                       | `500ms`                         |
| `fragment-blur`               | a length                                                     | `3px`                           |
| `glow`                        | `on`, `off`                                                  | `on`                            |
| `glow-1`, `glow-2`, `glow-3`  | colours of the three shapes                                  | `#9440e3`, `#41d1ff`, `#dce354` |
| `glow-fade`                   | the colour each shape fades to                               | `rgb(255 255 255 / 0.1)`        |
| `glow-opacity`                | 0 to 1                                                       | `1`                             |
| `glow-blur`                   | a length                                                     | `70px`                          |
| `glow-drift`                  | how long the glow takes to move to the next slide's place    | `2500ms`                        |
| `glow-hue`                    | an angle                                                     | `0deg`                          |
| `glow-at`                     | a glow place                                                 | `full`                          |

Transitions:

- `view`: the slide fades out, then the next fades in, both blurred; blocks with the same `morph` on both slides move and resize between them.
- `fade-out`: the same fade out then in, without moving blocks.
- `fade`: both slides cross-fade.
- `slide-left`, `slide-up`: the next slide pushes in from the right or from below; going back reverses it.
- `none`: the slide changes at once.

Steps: `blur` fades a step in from a blur, `rise` also lifts it 12px, `fade` only fades it.

On a `<slide>`:

- `transition`: the transition into this slide, one of the values above.
- `glow`: where this slide's glow sits: `full`, `top`, `bottom`, `left`, `right`, `top-left`, `top-right`, `bottom-left`, `bottom-right`, `center`, or `none` for no glow. Left out, the place follows the layout and changes from slide to slide.
- `glow-seed`: any text; the same seed on the same page number always gives the same shapes.
- `glow-opacity`: 0 to 1, this slide only.
- `glow-hue`: degrees, this slide only.

`check` reports an unknown transition or glow place and a `morph` name used twice in one slide. With reduced motion, turns are instant and the glow does not move.
