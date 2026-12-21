## Components

| Tag                  | Attributes                                                                                                                           | Notes                                                                                                                             |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------- |
| `ryugi-button`       | `variant` (filled, outlined, borderless), `size` (small, middle, large), `block`, `loading`, `disabled`, `shape`, `type`, `icon`     | children are the label                                                                                                            |
| `ryugi-action-icon`  | `icon`, `size`, `disabled`, `title`, `aria-label`                                                                                    | icon-only button; always label it                                                                                                 |
| `ryugi-tooltip`      | `content`, `placement`, `open`                                                                                                       | native button trigger; opens on hover/focus                                                                                       |
| `ryugi-popover`      | `content`, `placement`, `trigger="hover"`                                                                                            | native button trigger; opens on click                                                                                             |
| `ryugi-menu`         | `label`, `icon`, `placement`, `disabled`                                                                                             | `ryugi-menu-item` children (`value`, `icon`, `disabled`); the chosen item's `value` arrives in `ryugi-change` and is not restored |
| `ryugi-input`        | `type`, `size`, `variant`, `allowClear`, `placeholder`, `value`, `disabled`, `name`, `aria-label`                                    |                                                                                                                                   |
| `ryugi-textarea`     | `rows`, `size`, `variant`, `placeholder`, `value`, `disabled`, `name`                                                                |                                                                                                                                   |
| `ryugi-input-number` | `value`, `min`, `max`, `step`, `precision`, `controls`, `size`, `variant`, `placeholder`, `disabled`                                 |                                                                                                                                   |
| `ryugi-slider`       | `value`, `min`, `max`, `step`, `disabled`                                                                                            |                                                                                                                                   |
| `ryugi-slider-input` | `value`, `min`, `max`, `step`, `controls`, `size`, `variant`, `disabled`                                                             | slider plus exact number; the default for tuning a value                                                                          |
| `ryugi-switch`       | `checked`, `loading`, `size`, `disabled`, `name`                                                                                     |                                                                                                                                   |
| `ryugi-checkbox`     | `checked`, `shape`, `size`, `disabled`, `name`                                                                                       | children are the label                                                                                                            |
| `ryugi-segmented`    | `value`, `size`, `variant` (filled, outlined), `block`, `glass`, `shadow`, `vertical`, `disabled`                                    | `ryugi-segment value` children                                                                                                    |
| `ryugi-select`       | `value`, `placeholder`, `size`, `variant`, `allowClear`, `showSearch`, `loading`, `mode` (multiple, tags), `disabled`                | `ryugi-option value` children                                                                                                     |
| `ryugi-radio-group`  | `value`, `horizontal`, `gap`, `size`, `disabled`                                                                                     | `ryugi-radio value` children                                                                                                      |
| `ryugi-color-picker` | `value`, `alpha`, `defaultFormat` (hex, rgb, hsl), `trigger` (swatch, field, chip), `size`, `disabled`                               |                                                                                                                                   |
| `ryugi-card`         | `variant` (filled, outlined, borderless), `shadow`, `glass`, `clickable`                                                             | children kept, nested components too                                                                                              |
| `ryugi-text`         | `type` (secondary, success, warning, danger, info), `strong`, `code`, `italic`, `underline`, `delete`, `mark`, `align`, `weight`     |                                                                                                                                   |
| `ryugi-tag`          | `variant` (filled, outlined, borderless, solid), `size`, `shape` (normal, round), `color`, `closable`                                |                                                                                                                                   |
| `ryugi-alert`        | `type` (success, info, warning, error, secondary), `variant` (soft, outlined, plain), `title`, `description`, `showIcon`, `closable` | text children are the title when `title` is absent                                                                                |
| `ryugi-progress`     | `percent`, `size`, `status`                                                                                                          |                                                                                                                                   |
| `ryugi-badge`        | `count`, `dot`, `status`, `text`, `showZero`, `size`, `color`                                                                        | wraps an avatar or stands alone                                                                                                   |
| `ryugi-avatar`       | `src`, `alt`, `size`, `shape`                                                                                                        |                                                                                                                                   |
| `ryugi-divider`      | `orientation`, `dashed`                                                                                                              |                                                                                                                                   |
| `ryugi-icon`         | `name`, `size`, `stroke-width` (2)                                                                                                   | decorative Lucide icon in `currentColor`                                                                                          |

Option children look the same for every list control:

```html
<ryugi-select id="layout" value="sidebar" placeholder="Choose layout">
  <ryugi-option value="sidebar">Sidebar</ryugi-option>
  <ryugi-option value="tabs">Top tabs</ryugi-option>
</ryugi-select>
<ryugi-menu id="actions" label="More" icon="ellipsis">
  <ryugi-menu-item value="copy" icon="copy">Copy link</ryugi-menu-item>
  <ryugi-menu-item value="delete" icon="trash-2" disabled>Delete</ryugi-menu-item>
</ryugi-menu>
```

Icons (`icon` attributes and `ryugi-icon name`) are Lucide kebab-case names; find them with `adeck icons <english words>`. Unknown names become runtime warnings. Preview icons map to the app's existing business icons when implementing the design.
