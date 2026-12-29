# iPad screens

For a product that runs on iPad. Read this before the first iPad board.

## The device

Use one `<ryugi-ipad-shell>` per iPad board (`start --artifact <artifact> --help --mockup` prints its guide). It draws the screen, status bar and home indicator. Use the screen size for the board unless you add `bezel` to show the hardware.

| iPad | `model` | Screen | With `bezel` |
| --- | --- | --- | --- |
| 11-inch iPad Pro (M5) | `ipad-pro-11` (default) | 834×1210 | 930×1306 |
| iPad (A16) | `ipad-a16` | 820×1180 | 932×1292 |

Portrait is the default. For landscape, set `orientation="landscape"` and swap the board width and height. For example, `<ryugi-ipad-shell model="ipad-a16" orientation="landscape" bezel>` takes a 1292×932 board. Its content has 1180×820 to work with.

Set the clock with `time="10:08"` and the theme with `appearance="light"` or `appearance="dark"`. Use `hide="status"`, `hide="home"` or `hide="all"` to omit system UI. Never draw a second set by hand.

## On the screen

Normal flow already starts below the status bar (`--safe-top`, 32px). Position controls anchored to the screen edges using `var(--safe-top)` and `var(--safe-bottom)` (20px). Hiding system UI leaves both insets in place.

Build navigation and content from `tokens.css`. When the same page appears in both orientations, show how it uses the extra width, for example a list beside its detail. Give each `<ryugi-icon>` both a Lucide `name` and an SF Symbol `symbol` as in [the iPhone icon guidance](ios.md#icons).
