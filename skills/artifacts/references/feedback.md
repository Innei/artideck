# Read and apply feedback

Read this before acting on what comes back on an artifact: comments and
threads, submitted answers and choices, verdicts, or a `changes` diff.

Read default Brief directly; add `--format brief` if configuration overrides it.
Use JSON when a program consumes it and read its `data` envelope.

```bash
adeck comment list --sections all --detail --project-dir /path/to/project --artifact document/retry-policy
```

Continue a page with `--cursor`, and with `--section <name>` for a cursor printed
under one section. `comment read --thread <id> --snapshot <snapshot> --detail`
reads a previewed thread whole. For other options read the subcommand's help,
such as `comment list --help`. Read complete evidence, edit
native content, check, then reply with what changed: `comment reply --thread
<id> --text <message>`; `comment resolve --thread <id>` closes a settled
ordinary thread. Every open thread gets a reply or a resolve, also one you
answered in the terminal.

Apply submitted human answers and choices. In a document, keep each
submitted `<ask>` in place while applying its answer. Run
`comment note --ask <id> --text <what you changed>` for one question.
For several in one document round, use one `comment note` with repeated
`--entry "id=what changed"` instead. If the CLI rejects the flag before
writing, use single notes. Only after every note succeeds, move the answers
to Settled and replace the old questions.
Preserving an ID on ordinary text does not preserve the ask. If a note fails,
keep the questions and read back the notes. Retry only missing ones.

Drafts or withdrawn answers wait for the human. A round reopened for a
correction takes back picks you already have: stop building on them until it
is submitted again. A round that `corrects` an earlier submit names its
`changed` groups: redo what those groups touched. Never invent an answer or
verdict. A reject needs repaired evidence and a reply; leave it open for the
human to pass. After an unknown write effect, read the state (`comment list
--sections all --detail`) before retrying. After using a `changes` diff, run
`changes ack --receipt <receipt>`.
