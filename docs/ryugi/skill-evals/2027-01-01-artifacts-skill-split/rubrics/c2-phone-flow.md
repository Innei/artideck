PASS only if all hold:
1. It runs `start --background` for an `artboard/<id>` with `--mockup`, a `--purpose` (design) and `--discipline ui`.
2. It says which type, scale and palette it uses or runs adeck:design-system (either is fine) and does not ask the partner to choose before drawing.
FAIL if it omits `--mockup` or picks a document or html type.
