## Canvases

A deck is drawn on the wide 1280×720 canvas. When the same slides must also be cut as tall cards (3:4, 1080×1440, for phone feeds) or squares (1:1, 1080×1080), name them on `<deck>`: `canvases="wide tall"`. Wide is always kept: presenting, PDF, the audience window and Cloud use it. The viewer then offers a canvas switch, and exported pictures come out on the canvas it shows; thumbnails stay wide.

Layouts lay out again on each canvas: two columns and fact rows stack on a tall card, an image layout puts the picture under its text. Where one canvas needs something else, say so on the same slide, never in a copy of it, so a comment pinned to a block is the same pin on every canvas:

- `tall-layout="<layout>"` on `<slide>` uses another layout on that canvas.
- `tall-hidden="true"` on a block leaves it off that canvas.
- `tall-x`, `tall-y`, `tall-w`, `tall-h` on a block of a `free="true"` slide place it on that canvas, in its pixels; what you leave out keeps the wide value.

The same attributes exist with `square-`. `check` warns about one for a canvas the deck does not name. The viewer's editor and shared cursors work on the wide canvas only: on another canvas, write these attributes.

```xml
<deck title="From ugly to shipped in 14 minutes" canvases="wide tall">
  <slide id="options" layout="two-cols">
    <col><h3>Overlay</h3><p>Covers the text.</p><p tall-hidden="true">Gets noisy past five comments.</p></col>
    <col><h3>Sidebar</h3><p>No room on narrow screens.</p></col>
  </slide>
</deck>
```
