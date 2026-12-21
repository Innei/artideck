## Data sources in other languages

A source in another language names the command that starts it in `run`, and, for a compiled language, the command that builds it in `build`; both are lists of strings, the program first. `{dir}` stands for the source's folder and `{out}` for its build folder, which the hub keeps outside `sources/` (it is never published); `build` must write what it makes into `{out}`, never into the source folder, and `{out}` needs `build`. `args` are appended to `run`. The hub builds before a run whenever the build command or any visible file of the folder changed since the last build, one build at a time per source, within 10 minutes; a failed build is the run's error. `adeck report refresh --rebuild` builds again after a toolchain upgrade.

```jsonc
// Go
{ "title": "Requests per minute", "script": "main.go",
  "build": ["go", "build", "-buildvcs=false", "-o", "{out}/rpm", "."], "run": ["{out}/rpm"] }
// Rust: Cargo.toml and src/main.rs in the folder, its target folder in {out}
{ "title": "Queue depth", "script": "src/main.rs",
  "build": ["cargo", "build", "--release", "--quiet", "--target-dir", "{out}"],
  "run": ["{out}/release/queue-depth"] }
// Python, nothing to build
{ "title": "Sales", "script": "collect.py", "run": ["python3", "{dir}/collect.py"] }
```

A build runs in the source's folder; a run has the project root as cwd. Both get the hub's env with the project's `.env` and `.env.local` laid over it.

A source's own program (a `run` starting with `{out}` or `{dir}`) shows in `ps` as `Artideck report source <report-id>/<source-id> (<version>)`.
