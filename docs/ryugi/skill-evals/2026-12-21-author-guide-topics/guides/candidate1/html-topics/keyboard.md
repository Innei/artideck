## iOS keyboard

```html
<ryugi-ios-shell>
  <div class="composer" style="bottom: calc(var(--keyboard-height) + 12px)">…</div>
  <ryugi-ios-keyboard suggestions="artifact 和 的 功能">
    <div class="format-bar">…</div>
  </ryugi-ios-keyboard>
</ryugi-ios-shell>
```

| Attribute     | Values                                                                                                                                                                  |
| ------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `lang`        | from the nearest `lang`: `zh…` draws the pinyin keyboard (candidate row, 拼 on the space bar, Chinese punctuation on the numbers layout), anything else the English one |
| `layout`      | `letters` (default) or `numbers`                                                                                                                                        |
| `shift`       | capitals and a filled shift arrow; without it the letters are lower case                                                                                                |
| `suggestions` | space-separated words: the three predictive cells in English, the candidate row in pinyin                                                                               |
| `composing`   | pinyin only: the first candidate is highlighted as the one space commits; the pinyin itself is marked text in the product's own field                                   |
| `return-key`  | `return` (default, ↵) or `send` (blue key with an up arrow)                                                                                                             |
| `hide`        | `suggestions` drops the bar above the keys                                                                                                                              |

Put it directly inside `<ryugi-ios-shell>`: it pins itself to the bottom of the screen, 328px tall in English, 329px in pinyin, 284px without the bar, and sets `--keyboard-height` on the shell so content above it can clear it. Its children are the input accessory: the product's own toolbar or format bar, written in the product's style, sitting directly on top of the keyboard (iOS floats bars 16px from the sides and 10px above the keys; give the bar those margins). Tapping 123/ABC switches the layout and shift toggles; keys do not type. It follows the appearance like the controls.
