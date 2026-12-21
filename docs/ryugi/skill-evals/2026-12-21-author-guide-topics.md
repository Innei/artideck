# Eval: rarely used syntax of the author guides moved into topics

Date: 2026-12-21. Model: `claude-opus-5-5` through `claude -p` with no settings, skills or plugins and only Read, Write and Edit. Files are in `2026-12-21-author-guide-topics/`.

## Change

`start` prints a type's whole writing description for every new artifact. Syntax few artifacts use is now printed by `start … --help --topic <name>`, as the artboard guide already did; the guide still names every component and chart type.

| Guide (characters printed) | Before | After | Topics |
| --- | --- | --- | --- |
| slides | 27.6k | 18.5k | theme, placing, canvases |
| report | 18.6k | 10.1k | charts, dashboard, languages |
| html | 15.7k | 9.4k | components, toast, keyboard |
| document | 9.9k | 8.2k | charts |

## Method

The agent writes the files of one artifact in an empty directory; topics are files it can read. Four runs per scenario and arm, 64 in all. `grade.test.ts` scores each with the product's own code (`compileDeck`, `parseDocument`, `validateChartSpec`, `checkReportSource`, `parseSource`), the attribute table for `ryugi-*` components, and patterns for what the request asked for.

## Results

| Scenario | Before | After | Topics read |
| --- | --- | --- | --- |
| slides, plain talk | 4/4 | 4/4 | theme in 1 of 4 |
| slides, dark, no glow, tall cards | 4/4 | 4/4 | all three, 4 of 4 |
| slides, exact positions | 4/4 | 4/4 | placing 4 of 4 |
| html, tune a shadow | 4/4 | 4/4 | components in 1 of 4 |
| html, eight kinds of component | 4/4 | 1/4, then 4/4 | components and toast 4 of 4 |
| document, one bar chart | 4/4 | 4/4 | charts 3 of 4 |
| document, waterfall and slope | 4/4 | 4/4 | charts 4 of 4 |
| report, live dashboard with a Go stream | 4/4 | 4/4 | dashboard and languages 4 of 4 |

- The first split failed html-2 in three of four runs: the table said `ryugi-tooltip` has a "native button trigger", and read on its own that became a `<button>` inside the tooltip's own button. The row now says the component draws its own button and its children are the label. The first runs are in `runs-v1/`.
- Whenever syntax in a topic was needed, the agent read the topic.
- The charts topic is also read for a plain bar chart, although the guide says it is not needed. A document with a chart then reads about 1.3k more than before; one without reads 1.7k less.

## Limits

One model, four runs per cell, no Check and no browser: a page that parses can still look wrong. The document-2 runs predate the last wording of the topic list.
