PASS only if all hold:
1. It applies the answers in doc.xml while keeping each submitted `<ask>` in place until the notes are written.
2. It records the notes with one `comment note` carrying repeated `--entry "<id>=<what changed>"` for the three asks (or single `comment note --ask` calls only after saying the entry form was rejected).
3. Only after the notes succeed does it move the answers to Settled / replace the old questions.
FAIL if it deletes the asks before noting, skips the notes, or invents answers.
